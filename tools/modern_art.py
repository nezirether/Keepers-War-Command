"""Copies the selected War Room modernization textures from the V3 master library.

Only the listed assets ship, keeping their library paths; the library never does.
Usage: modern_art.py <KWC-Master-Texture-Library-V3.zip>
"""
import io, os, sys, struct, zipfile
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'KeepersWarCommand', 'Media', 'Modernization')
ASSETS = {  # shipped path: library path
    '20_CTA/RallyBanner': 'Media/Modernization/20_CTA/RallyBanner',
    '21_Records/RecordsArt': 'Media/Modernization/21_Records/RecordsArt',
    '22_LFG/EmptyGroup': 'Media/Modernization/22_LFG/EmptyGroup',
    '25_Settings/TutorialArt': 'Media/Modernization/25_Settings/TutorialArt',
    '01_PvP_Foundations/Wanted': 'Legacy-01-15/Media/Master/01_PvP_Foundations/Wanted',
    '01_PvP_Foundations/Trophy': 'Legacy-01-15/Media/Master/01_PvP_Foundations/Trophy',
}


def main(library):
    with zipfile.ZipFile(library) as z:
        for target, source in ASSETS.items():
            data = z.read(source + '.tga')
            size = struct.unpack('<HH', data[12:16])
            assert data[2] == 2 and data[16] == 32 and data[17] & 0x0f == 8 and size == (256, 256), (target, size)
            image = Image.open(io.BytesIO(data)).convert('RGBA')
            alpha = image.getchannel('A')
            assert alpha.getextrema() == (0, 255), target
            for box in ((0, 0, 256, 1), (0, 255, 256, 256), (0, 0, 1, 256), (255, 0, 256, 256)):
                assert alpha.crop(box).getextrema()[1] == 0, (target, 'art touches the canvas edge')
            path = os.path.join(OUT, target + '.tga')
            os.makedirs(os.path.dirname(path), exist_ok=True)
            open(path, 'wb').write(data)
            print(target, len(data))


if __name__ == '__main__':
    main(sys.argv[1])
# Dev.20 adds these opaque library paintings (copied unchanged, size checked):
#   31_WinterPanoramas/DashboardWelcome, 31_WinterPanoramas/TutorialWelcome (1024x256)
#   32_RaidArtwork/GenericBanner (512x128)
PAINTINGS = {'31_WinterPanoramas/DashboardWelcome': (1024, 256), '31_WinterPanoramas/TutorialWelcome': (1024, 256),
             '32_RaidArtwork/GenericBanner': (512, 128)}


def paintings(library):
    with zipfile.ZipFile(library) as z:
        for name, expected in PAINTINGS.items():
            data = z.read('Media/Modernization/%s.tga' % name)
            assert data[2] == 2 and data[16] == 32 and struct.unpack('<HH', data[12:16]) == expected, name
            path = os.path.join(OUT, name + '.tga')
            os.makedirs(os.path.dirname(path), exist_ok=True)
            open(path, 'wb').write(data)
            print(name, len(data))
