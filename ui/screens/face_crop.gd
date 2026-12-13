class_name FaceCrop
extends RefCounted
## A portrait cropped to the box it is shown in, centred on the face.

## Margin kept around the face, as a share of the head size per side.
const FACE_MARGIN: float = 0.12


## Crops `picture` to a box of `aspect` (width / height), centred on `face` (image fractions).
static func crop(picture: Texture2D, face: Rect2, aspect: float) -> Texture2D:
	var cropped: AtlasTexture = AtlasTexture.new()
	cropped.atlas = picture
	cropped.region = region(picture.get_size(), face, aspect)
	return cropped


## Pixel region of an image of `size` that shows the whole `face` (image fractions) with a
## margin, at `aspect`, centred on the face and kept inside the image.
static func region(size: Vector2, face: Rect2, aspect: float) -> Rect2:
	var head: Rect2 = Rect2(face.position * size, face.size * size)
	var crop_size: Vector2 = head.size * (1.0 + 2.0 * FACE_MARGIN)
	if crop_size.x / crop_size.y < aspect:
		crop_size.x = crop_size.y * aspect
	else:
		crop_size.y = crop_size.x / aspect
	var fit: float = minf(1.0, minf(size.x / crop_size.x, size.y / crop_size.y))
	crop_size *= fit
	var corner: Vector2 = head.get_center() - crop_size / 2.0
	corner = corner.clamp(Vector2.ZERO, size - crop_size)
	return Rect2(corner, crop_size)
