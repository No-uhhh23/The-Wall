"""cut2.py in out x,y [x,y ...]: after cut.py, floods what is still backdrop, from points in the cut picture."""
import cv2,sys,numpy as np
im=cv2.imread(sys.argv[1]); b=cv2.bilateralFilter(im,7,12,5); h,w=im.shape[:2]; M=np.zeros((h,w),'u1')
for s in sys.argv[3:]:
    m=np.zeros((h+2,w+2),'u1'); x,y=map(int,s.split(",")); cv2.floodFill(b.copy(),m,(x,y),0,(1,1,1),(1,1,1),4|cv2.FLOODFILL_MASK_ONLY|(255<<8)); m=m[1:-1,1:-1]; print(s,(m>0).sum()); M|=m
M=cv2.morphologyEx(M,cv2.MORPH_CLOSE,np.ones((5,5),'u1')); M=cv2.dilate(M,np.ones((3,3),'u1')); a=cv2.GaussianBlur((M>0).astype('f4'),(3,3),0)[...,None]; o=im*(1-a)+255*a
f=(o.min(2)<246).astype('u1'); g=cv2.dilate(cv2.morphologyEx(f,cv2.MORPH_OPEN,np.ones((5,5),'u1')),np.ones((5,5),'u1')); o[(f>0)&(g==0)]=255
n,l,st,_=cv2.connectedComponentsWithStats((o.min(2)<246).astype('u1')); k=1+st[1:,4].argmax(); o[(l!=k)&(l>0)]=255; cv2.imwrite(sys.argv[2],o.astype('u1'))
