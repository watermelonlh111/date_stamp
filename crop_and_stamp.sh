#!/bin/bash
# Add Kodak-style date stamp, preserve original resolution.
# Crop slightly if near 2:3 ratio; otherwise pad with white to make exact 2:3 for printing.

shopt -s nullglob

OUTDIR="date_stamp"
mkdir -p "$OUTDIR"

# Collect files (case-insensitive jpeg/jpg)
files=( *.jpg *.JPG *.jpeg *.JPEG )
total=${#files[@]}
if [ "$total" -eq 0 ]; then
  echo "No JPG/JPEG files found in this folder."
  exit 1
fi

echo "Starting date-stamp watermarking..."
echo "Found $total files."
echo "-----------------------------------"

# aspect ratio thresholds
TARGET_LAND=1.5          # 3:2 (width/height)
TARGET_PORT=0.66666667   # 2:3 (width/height)
THRESHOLD=0.03           # relative difference threshold (3%)

count=0
for file in "${files[@]}"; do
  count=$((count+1))
  echo "[$count/$total] Processing: $file"

  # Extract shooting date (first 10 characters YYYY:MM:DD)
  DATE_RAW=$(magick identify -format "%[EXIF:DateTimeOriginal]" "$file" 2>/dev/null || true)
  DATE=$(echo "$DATE_RAW" | cut -c1-10)
  if [ -z "$DATE" ]; then
    echo "  -> No EXIF DateTimeOriginal found, skipping..."
    continue
  fi
  # Format date
  DATE=$(echo "$DATE" | sed 's/:/\//g')
  echo "  -> Date extracted: $DATE"

  # Original dimensions
  WIDTH=$(magick identify -format "%w" "$file")
  HEIGHT=$(magick identify -format "%h" "$file")
  RATIO=$(awk -v w=$WIDTH -v h=$HEIGHT 'BEGIN{printf "%.6f", w/h}')
  echo "  -> Original size: ${WIDTH}x${HEIGHT} (ratio ${RATIO})"

  # Decide if close to 3:2 or 2:3
  CROP_NEEDED=false
  if [ "$WIDTH" -ge "$HEIGHT" ]; then
    # Landscape: compare to 3:2
    DIFF=$(awk -v r=$RATIO -v t=$TARGET_LAND 'BEGIN{print (r>t)?(r-t)/t:(t-r)/t}')
    IS_CLOSE=$(awk -v d=$DIFF -v th=$THRESHOLD 'BEGIN{print (d<=th)?1:0}')
    if [ "$IS_CLOSE" -eq 1 ]; then
      CROP_NEEDED=true
      TARGET_W=$WIDTH
      TARGET_H=$(awk -v w=$WIDTH -v t=$TARGET_LAND 'BEGIN{printf "%d", w/t}')
    fi
  else
    # Portrait: compare to 2:3
    DIFF=$(awk -v r=$RATIO -v t=$TARGET_PORT 'BEGIN{print (r>t)?(r-t)/t:(t-r)/t}')
    IS_CLOSE=$(awk -v d=$DIFF -v th=$THRESHOLD 'BEGIN{print (d<=th)?1:0}')
    if [ "$IS_CLOSE" -eq 1 ]; then
      CROP_NEEDED=true
      TARGET_H=$HEIGHT
      TARGET_W=$(awk -v h=$HEIGHT -v t=$TARGET_PORT 'BEGIN{printf "%d", h*t}')
    fi
  fi

  # Determine font size: 4% of shorter dimension
  MIN_DIM=$(( WIDTH < HEIGHT ? WIDTH : HEIGHT ))
  POINTSIZE=$(awk -v m=$MIN_DIM 'BEGIN{printf "%d", m*0.04}')
  echo "  -> Using font size: $POINTSIZE"
  
  # Calculate safe margin (5% of shorter side)
  SAFE_MARGIN=$(awk -v m=$MIN_DIM 'BEGIN{printf "%d", m*0.05}')

  if [ "$CROP_NEEDED" = true ]; then
    echo "  -> Aspect close to 2:3. Crop to ${TARGET_W}x${TARGET_H} and add stamp."
    magick "$file" -gravity center -crop ${TARGET_W}x${TARGET_H}+0+0 +repage \
      miff:- | \
    magick miff:- \
      \( +clone -background black -shadow 55x3+2+2 \) \
      -font "/Users/hoo/Library/Fonts/digital-7 (mono italic).ttf" \
      -fill "rgba(190,80,50,0.65)" \
      -gravity SouthEast \
      -pointsize $POINTSIZE \
      -annotate +${SAFE_MARGIN}+${SAFE_MARGIN} "$DATE" \
      +swap -background none -layers merge +repage \
      -quality 95 \
      "$OUTDIR/$file"

    echo "  -> Saved to $OUTDIR/$file"
    echo ""
  else
    echo "  -> Aspect not close to 2:3. Preserve original ratio, add stamp, then pad with white."
    magick "$file" \
      miff:- | \
    magick miff:- \
      \( +clone -background black -shadow 55x3+2+2 \) \
      -font "/Users/hoo/Library/Fonts/digital-7 (mono italic).ttf" \
      -fill "rgba(190,80,50,0.65)" \
      -gravity SouthEast \
      -pointsize $POINTSIZE \
      -annotate +${SAFE_MARGIN}+${SAFE_MARGIN} "$DATE" \
      +swap -background none -layers merge +repage \
      -background white -gravity center \
      -extent $(awk -v w=$WIDTH -v h=$HEIGHT 'BEGIN{ if(w/h>1.5) {printf "%d", w} else {printf "%d", int(w/ (w/h*2/3))} }')x$(awk -v w=$WIDTH -v h=$HEIGHT 'BEGIN{ if(w/h>1.5) {printf "%d", int(h*1.5*(h/w))} else {printf "%d", h} }') \
      -quality 95 \
      "$OUTDIR/$file"

    echo "  -> Saved to $OUTDIR/$file"
    echo ""
  fi

done

echo "-----------------------------------"
echo "All done! $count/$total files processed."
echo "Watermarked images are in the '$OUTDIR' folder."
