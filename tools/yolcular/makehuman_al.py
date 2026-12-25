"""MakeHuman'ın CC0 insan ağından yalnızca baş kısmını ve baş ayarlarını makehuman_kafa.npz içine alır.

    python makehuman_al.py <makehuman deposu>/makehuman/data
Kaynak: https://github.com/makehumancommunity/makehuman (varlıklar CC0 1.0, LICENSE.ASSETS.md). Program kodu alınmaz."""
import glob, os, sys
import numpy as np

data = sys.argv[1]
verts, faces, group = [], [], ""
for line in open(data + "/3dobjs/base.obj"):
	s = line.split()
	if not s:
		continue
	if s[0] == "v":
		verts.append([float(x) for x in s[1:4]])
	elif s[0] == "g":
		group = s[1]
	elif s[0] == "f" and group in ("body", "helper-l-eye", "helper-r-eye"):
		faces.append((group, [int(x.split("/")[0]) - 1 for x in s[1:]]))
verts = np.array(verts, np.float32)
eye = {side: sorted({i for g, f in faces if g == f"helper-{side}-eye" for i in f}) for side in "lr"}
height = verts[eye["l"], 1].mean()
quads = np.array([f for g, f in faces if g == "body" and verts[f, 1].mean() > height - 2.6], np.int32)
keep = np.unique(np.concatenate([quads.ravel(), eye["l"], eye["r"]]))
index = np.full(len(verts), -1, np.int32)
index[keep] = np.arange(len(keep))
out = {"verts": verts[keep], "quads": index[quads], "eye_l": index[eye["l"]], "eye_r": index[eye["r"]]}
names = [f"macrodetails/caucasian-{s}-{a}" for s in ("male", "female") for a in ("young", "old", "child")]
names += [f"macrodetails/universal-{s}-{a}-averagemuscle-{w}weight" for s in ("male", "female") for a in ("young", "old", "child") for w in ("min", "average", "max")]
for folder in ("head", "nose", "mouth", "eyes", "eyebrows", "chin", "cheek", "ears", "forehead", "neck", "asym"):
	names += sorted(f"{folder}/{os.path.basename(p)[:-7]}" for p in glob.glob(f"{data}/targets/{folder}/*.target"))
for name in names:
	move = np.zeros((len(keep), 3), np.float32)
	for line in open(f"{data}/targets/{name}.target"):
		s = line.split()
		if len(s) == 4 and s[0].isdigit() and index[int(s[0])] >= 0:
			move[index[int(s[0])]] = [float(x) for x in s[1:]]
	used = np.nonzero(np.abs(move).sum(1))[0]
	if len(used):
		out["t:" + name] = np.concatenate([used[:, None].astype(np.float32), move[used]], 1).astype(np.float32)
np.savez_compressed(os.path.join(os.path.dirname(os.path.abspath(__file__)), "makehuman_kafa.npz"), **out)
print(len(keep), len(quads), len(out))
