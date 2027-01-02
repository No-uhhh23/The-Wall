"""What is woven into the ring's banners: the dragon's head, the whirl of claws from under the fighters' feet, a braided border.
  python banner.py <out dir>      writes banner.webp"""
import sys
sys.argv[2:] = ["64"]
from ring import *

em = np.zeros((1536, 512), np.float32); cl = Clay((-1.2, -.66, -.02), (.78, .62, .44), .0055); head(cl, gape=.55); I_ = cl.D < 0; d_ = (I_.shape[2] - np.argmax(I_[:, :, ::-1], axis=2)) * I_.any(2) * 1.; yy, xx = np.meshgrid(np.arange(1536), np.arange(512), indexing="ij"); w_ = 1.6; mx, my = (xx - 256) / 512 * w_, (520 - yy) / 512 * w_; a_ = -.42; k_ = .80
u_, v_ = (mx * np.cos(a_) - my * np.sin(a_)) / k_ - .24, (mx * np.sin(a_) + my * np.cos(a_)) / k_ - .02; s_ = lambda A: nd.map_coordinates(A, [(u_ + 1.2) / .0055, (v_ + .66) / .0055], order=1, cval=0.); mask = sm(.35, .65, s_(I_.any(2) * 1.)); e_ = cv2.GaussianBlur(d_.astype(np.float32), (0, 0), 1.2); line = sm(.55, 1.7, np.hypot(nd.sobel(e_, 0), nd.sobel(e_, 1)) / 8); line = np.where(nd.binary_erosion(I_.any(2), iterations=3), line, 0); em = mask * (1 - .85 * s_(line))
for k in range(3): q_ = np.linspace(0, 1, 60); an_ = k * 2 * PI / 3 + q_ * 2.1; rr_ = 18 + 105 * q_; wd = 3 + 19 * np.sin(PI * np.minimum(q_ * 1.05, 1)) ** .8; em = np.maximum(em, np.max([np.clip(w - np.hypot(xx - 256 - r * np.sin(a), yy - 1010 - r * np.cos(a)) + .5, 0, 1) for r, a, w in zip(rr_, an_, wd)], axis=0))
em = np.maximum(em, np.clip(4.5 - np.abs(np.hypot(xx - 256, yy - 1010) - 148), 0, 1)); ed = np.minimum(np.minimum(xx, 511 - xx), yy); em = np.maximum(em, np.clip(5 - np.abs(ed - 26), 0, 1)); t_ = yy / 58. * PI
for sg in (1, -1): em = np.maximum(em, np.clip(6 - np.abs(np.minimum(xx, 511 - xx) - 54 - sg * 12 * np.sin(t_)), 0, 1) * (yy > 40))
from PIL import Image
Image.fromarray((em * 255).astype(np.uint8)).save(OUT + "/banner.webp", quality=92)
