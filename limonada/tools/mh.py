import gzip,json,numpy as np
ROOT='/tmp/claude-0/s/054079988178/scratchpad/assets/p_ara3d-data/package/assets/'
T={'Uint32Array':'<u4','Float32Array':'<f4','Uint8Array':'u1','Uint16Array':'<u2','Int32Array':'<i4','Int16Array':'<i2'}
def load(p):
    b=gzip.open(ROOT+p).read(); assert b[:4]==b'MHP1'
    n=int.from_bytes(b[4:8],'little'); h=json.loads(b[8:8+n]); base=8+n
    return h['meta'],{a['name']:np.frombuffer(b,T[a['type']],a['length'],base+a['offset']) for a in h['arrays']}
