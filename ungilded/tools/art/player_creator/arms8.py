"""python arms8.py LOOK, a name of armor8.LOOKS: every fight picture of a look of armor, as arms5.py makes them for an outfit. cells/LOOK_arms.pkl."""
import pickle, sys
from armor8 import *
LOOK = sys.argv[1]
use(LOOKS[LOOK]); A5.draw = draw; A = A5.all_sets()
own = set(range(64)) | set(HEX6); bad = [k for k, (S_, r) in A.items() if any(not set(np.unique(s).tolist()) <= own for s in S_)]; assert not bad, bad[:5]
CELLS.mkdir(parents=True, exist_ok=True); pickle.dump(A, open(CELLS / f'{LOOK}_arms.pkl', 'wb')); print(LOOK, len(A))
