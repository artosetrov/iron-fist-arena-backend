"""Purple enamel sits too close to the magenta key: the standard key strips it. For sheets of solid plates (no hollow pieces)
keep the keyed result only in a band along the outline and restore the raw paint inside it."""
import sys, numpy as np
from PIL import Image
from scipy import ndimage as ndi
for name in sys.argv[1:]:
    raw = np.asarray(Image.open(f'gen/{name}.png').convert('RGB')).astype(np.uint8)
    key = np.asarray(Image.open(f'work/{name}.png').convert('RGBA')).copy()
    empty = key[..., 3] < 16; lab, n = ndi.label(empty)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    small = bg[::2, ::2]; dist = ndi.distance_transform_edt(~small) * 2
    inside = np.kron(dist > 36, np.ones((2, 2), bool))[:bg.shape[0], :bg.shape[1]]
    key[inside, :3] = raw[inside]; key[inside, 3] = 255
    Image.fromarray(key, 'RGBA').save(f'work/{name}.png'); print(name, 'restored px', int(inside.sum()))
