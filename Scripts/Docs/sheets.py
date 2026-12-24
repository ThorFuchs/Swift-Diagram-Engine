"""The gallery's examples and overview images, for the engine pages.

The manifests under the gallery app's Resources/Examples name every example.
`swift run diagram-gallery-overview` draws all examples of an engine on one
sheet, in the order of the manifest. This module reads the manifests, cuts each
sheet into its fields and refuses a sheet that does not fit its manifest.

The numbers in `Layout` repeat those of
Apps/DiagramGallery/Sources/DiagramGallery/Overview.swift. The height of a
sheet follows from them and the number of examples, so a change there is
noticed here.
"""
import json
import math
import os

GALLERY = 'Apps/DiagramGallery'
EXAMPLES = f'{GALLERY}/Sources/DiagramGallery/Resources/Examples'
TIERS = ['simple', 'advanced', 'showcase']
THUMBNAIL_WIDTH = 480
CARD_SIZE = (960, 720)


class SheetError(Exception):
    pass


class Layout:
    width, margin, gap, padding, header, caption = 3600, 48, 20, 14, 80, 36

    def __init__(self, count):
        self.count = count
        self.columns = 4 if count <= 16 else 6 if count <= 60 else 9
        self.rows = math.ceil(count / self.columns)
        self.tile_width = (self.width - 2 * self.margin - (self.columns - 1) * self.gap) / self.columns
        self.art_width = self.tile_width - 2 * self.padding
        self.art_height = math.floor(self.art_width * .8 + .5)
        self.tile_height = self.art_height + self.caption + 2 * self.padding
        self.height = math.ceil(2 * self.margin + self.header + self.rows * self.tile_height
                                + max(self.rows - 1, 0) * self.gap)

    def art(self, index):
        """The drawing's field as (left, top, right, bottom), from the top left."""
        row, column = divmod(index, self.columns)
        left = self.margin + column * (self.tile_width + self.gap) + self.padding
        top = self.margin + self.header + row * (self.tile_height + self.gap) + self.padding
        return tuple(round(x) for x in (left, top, left + self.art_width, top + self.art_height))


def read_chapters(source, engine):
    """The engine's chapters in the order of the gallery app (Catalogue.swift)."""
    folder = os.path.join(source, EXAMPLES, engine)
    for name, key in (('catalog.json', 'types'), ('sections.json', 'sections')):
        path = os.path.join(folder, name)
        if os.path.isfile(path):
            with open(path, encoding='utf-8') as f:
                groups = json.load(f)[key]
            break
    else:
        raise SheetError(f'{engine}: the source has no example manifest')
    chapters = []
    for group in groups:
        examples = sorted(group['examples'], key=lambda e: TIERS.index(e['tier']) if e.get('tier') else 9)
        for example in examples:
            if not os.path.isfile(os.path.join(folder, example['file'])):
                raise SheetError(f'{engine}/{example["file"]} is missing')
        if examples:
            chapters.append({'title': group['title'], 'summary': group.get('summary') or '', 'examples': examples})
    return chapters


def engines_in(source):
    """The engines that have examples; none if the source has no gallery."""
    folder = os.path.join(source, EXAMPLES)
    return sorted(x for x in os.listdir(folder) if os.path.isdir(os.path.join(folder, x))) if os.path.isdir(folder) else []


def cut(sheet, count, out):
    """Writes out/card.webp and out/001.webp … and returns the thumbnail size."""
    from PIL import Image
    layout = Layout(count)
    with Image.open(sheet) as opened:
        if opened.size != (layout.width, layout.height):
            raise SheetError(f'{os.path.basename(sheet)} is {opened.width} × {opened.height}; '
                             f'{count} examples need {layout.width} × {layout.height}')
        image = opened.convert('RGB')
    os.makedirs(out)
    width = min(THUMBNAIL_WIDTH, round(layout.art_width))
    size = width, round(width * .8)
    for index in range(count):
        field = image.crop(layout.art(index))
        if field.convert('L').getextrema()[0] > 250:
            raise SheetError(f'{os.path.basename(sheet)}: field {index + 1} is empty')
        field.resize(size, Image.Resampling.LANCZOS).save(os.path.join(out, f'{index + 1:03}.webp'), quality=84, method=4)
    # The card shows whole columns, without the sheet's own heading.
    top = layout.margin + layout.header - layout.gap
    side = layout.margin - layout.gap
    # A sheet with few rows gives fewer columns, so that the card keeps its proportions.
    for columns in range(layout.columns, 0, -1):
        width = round(columns * (layout.tile_width + layout.gap) + layout.gap)
        box = side, top, side + width, top + round(width * CARD_SIZE[1] / CARD_SIZE[0])
        if box[3] <= image.height:
            break
    else:
        raise SheetError(f'{os.path.basename(sheet)} is too short for a card')
    image.crop(box).resize(CARD_SIZE, Image.Resampling.LANCZOS).save(os.path.join(out, 'card.webp'), quality=82, method=4)
    return size
