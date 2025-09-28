#!/bin/bash

# Create output folder if it doesn't exist
mkdir -p "date_stamp"

# Count total jpg/JPG files
total=$(ls *.jpg *.JPG 2>/dev/null | wc -l)

count=0

if [ "$total" -eq 0 ]; then
  echo "No JPG files found in this folder."
  exit 1
fi

echo "Starting date-stamp watermarking..."
echo "Found $total JPG files."
echo "-----------------------------------"

# Loop through all jpg/JPG files
shopt -s nullglob   # 让 *.jpg 匹配不到时返回空
for file in *.jpg *.JPG; do
  [ -e "$file" ] || continue
  count=$((count+1))
  echo "[$count/$total] Processing: $file"

  # Extract shooting date (first 10 characters)
  DATE=$(magick identify -format "%[EXIF:DateTimeOriginal]" "$file" | cut -c1-10)

  if [ -z "$DATE" ]; then
    echo "  -> No EXIF date found, skipping..."
    continue
  fi
  
  # Get width and height
  WIDTH=$(magick identify -format "%w" "$file")
  HEIGHT=$(magick identify -format "%h" "$file")
  MIN_DIM=$(( WIDTH < HEIGHT ? WIDTH : HEIGHT ))
  POINTSIZE=$(echo "$MIN_DIM*0.04" | bc)

  # Echo font size for info
  echo "  -> Using font size: $POINTSIZE"
  

  # Replace ":" with "/" for formatting
  DATE=$(echo $DATE | sed 's/:/\//g')
  echo "  -> Date extracted: $DATE"

  # Step 1: Add watermark to original image
  magick "$file" \
    \( +clone -background black -shadow 55x3+2+2 \) \
    -font "/Users/hoo/Library/Fonts/digital-7 (mono italic).ttf" \
    -fill "rgba(190,80,50,0.65)" \
    -gravity SouthEast \
    -pointsize $POINTSIZE \
    -annotate +100+100 "$DATE" \
    +swap -background none -layers merge +repage \
    "date_stamp/$file"

  echo "  -> Saved to date_stamp/$file"
  echo ""
done

echo "-----------------------------------"
echo "All done! $count/$total files processed."
echo "Watermarked images are in the 'date_stamp' folder."
