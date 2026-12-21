import os, gzip, struct, urllib.request, numpy as np

BASE = os.path.dirname(__file__)            # .../python
ROOT = os.path.abspath(os.path.join(BASE, '..'))
DATA = os.path.join(BASE, 'data')
os.makedirs(DATA, exist_ok=True)

FILES = {
 'train_images':'train-images-idx3-ubyte.gz',
 'train_labels':'train-labels-idx1-ubyte.gz',
 'test_images':'t10k-images-idx3-ubyte.gz',
 'test_labels':'t10k-labels-idx1-ubyte.gz',
}
MIRRORS = [
 'https://storage.googleapis.com/cvdf-datasets/mnist/',
 'http://yann.lecun.com/exdb/mnist/',
 'https://ossci-datasets.s3.amazonaws.com/mnist/',
]

def download():
    for k,fn in FILES.items():
        out = os.path.join(DATA, fn)
        if os.path.exists(out) and os.path.getsize(out) > 1000:
            print('have', fn)
            continue
        ok=False
        for m in MIRRORS:
            url = m+fn
            try:
                print('downloading', url)
                urllib.request.urlretrieve(url, out)
                ok=True
                break
            except Exception as e:
                print('fail', e)
        if not ok:
            raise RuntimeError('download failed for '+fn)

def read_images(path):
    with gzip.open(path,'rb') as f:
        magic,n,r,c = struct.unpack('>IIII', f.read(16))
        data = np.frombuffer(f.read(), dtype=np.uint8).reshape(n, r*c)
    return data

def read_labels(path):
    with gzip.open(path,'rb') as f:
        magic,n = struct.unpack('>II', f.read(8))
        data = np.frombuffer(f.read(), dtype=np.uint8)
    return data

if __name__ == '__main__':
    download()
    Xtr = read_images(os.path.join(DATA, FILES['train_images'])).astype(np.float32)/255.0
    ytr = read_labels(os.path.join(DATA, FILES['train_labels'])).astype(np.int64)
    Xte = read_images(os.path.join(DATA, FILES['test_images'])).astype(np.float32)/255.0
    yte = read_labels(os.path.join(DATA, FILES['test_labels'])).astype(np.int64)
    print(Xtr.shape, ytr.shape, Xte.shape, yte.shape)

    np.random.seed(1)
    H=32
    W1 = (np.random.randn(784,H)*0.1).astype(np.float32)
    b1 = np.zeros(H,dtype=np.float32)
    W2 = (np.random.randn(H,10)*0.1).astype(np.float32)
    b2 = np.zeros(10,dtype=np.float32)

    def softmax(z):
        z=z-np.max(z,axis=1,keepdims=True)
        e=np.exp(z); return e/np.sum(e,axis=1,keepdims=True)

    lr=0.1; batch=256; epochs=5
    for ep in range(epochs):
        idx=np.random.permutation(len(Xtr))
        Xs=Xtr[idx]; ys=ytr[idx]
        for i in range(0,len(Xs),batch):
            xb=Xs[i:i+batch]; yb=ys[i:i+batch]
            z1=xb@W1+b1
            a1=np.maximum(0,z1)
            z2=a1@W2+b2
            p=softmax(z2)
            n=xb.shape[0]
            yoh=np.zeros_like(p); yoh[np.arange(n), yb]=1
            dz2=(p-yoh)/n
            dW2=a1.T@dz2
            db2=np.sum(dz2,axis=0)
            da1=dz2@W2.T
            dz1=da1*(z1>0)
            dW1=xb.T@dz1
            db1=np.sum(dz1,axis=0)
            W2-=lr*dW2; b2-=lr*db2; W1-=lr*dW1; b1-=lr*db1
        def acc(X,y):
            a1=np.maximum(0,X@W1+b1)
            p=np.argmax(a1@W2+b2,axis=1)
            return (p==y).mean()
        print('epoch',ep+1,'train',acc(Xtr[:10000],ytr[:10000]),'test',acc(Xte,yte))

    np.savez(os.path.join(BASE,'model_float.npz'), W1=W1,b1=b1,W2=W2,b2=b2)
    np.save(os.path.join(DATA,'x_test_100.npy'), Xte[:100])
    np.save(os.path.join(DATA,'y_test_100.npy'), yte[:100])
    print('saved model_float.npz')
