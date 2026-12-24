"""Kabin radyosunun müziklerini üretir (assets/audio/radio/*.ogg). Gerekenler: python3, numpy, ffmpeg.
Çalıştırma: boş bir klasörde python3 tools/radyo_muzikleri.py. Kayıt kullanılmaz: bütün sesler burada hesaplanır.
Satie (1888) ve Bach (1722) eserlerinin telif süresi dolmuştur, öteki üç parça bu oyun için yazılmıştır."""
import numpy as np, subprocess, wave, sys
R=22050; rng=np.random.default_rng(761)
def hz(m): return 440*2**((m-69)/12)
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def m(s):
    v=N[s[0]]; i=1
    while s[i] in '#b': v+=1 if s[i]=='#' else -1; i+=1
    return v+12*(int(s[i:])+1)
def add(buf,at,x):
    i=int(at*R); n=min(len(x),len(buf)-i)
    if n>0: buf[i:i+n]+=x[:n]
def piano(note,dur,vel=.5,bright=1.0):
    f=hz(note); L=min(dur+1.2,7); t=np.arange(int(L*R))/R; x=np.zeros_like(t)
    for k in range(1,9):
        fk=f*k*np.sqrt(1+.0004*k*k)
        if fk>7000: break
        x+=np.sin(2*np.pi*fk*t+k)*(1/k**(1.5/bright))*np.exp(-t*(.55+f/900)*(.7+.45*k))
    x*=np.minimum(t*180,1)*np.where(t>dur,np.exp(-(t-dur)*4.5),1)
    return x*vel
def pad(note,dur,vel=.2,cut=5,att=2.5,det=.004):
    f=hz(note); t=np.arange(int((dur+att)*R))/R; x=np.zeros_like(t)
    for d in (-det,0,det*1.1):
        ph=2*np.pi*f*(1+d)*t+2*np.pi*rng.random()
        for k in range(1,cut+1): x+=np.sin(ph*k)/k**1.6
    env=np.minimum(t/att,1)*np.minimum((t[-1]-t)/att,1)
    return x*env*vel/3
def reed(note,dur,vel=.3):
    f=hz(note); t=np.arange(int((dur+.15)*R))/R
    v=1+.004*np.sin(2*np.pi*5.1*t)*np.minimum(t/.6,1); ph=2*np.pi*f*np.cumsum(v)/R
    x=sum(np.sin(ph*k)*a for k,a in ((1,1),(2,.45),(3,.4),(4,.15),(5,.12)))
    x+=.5*np.sin(ph*1.004)
    env=np.minimum(t/.09,1)*np.minimum((t[-1]-t)/.15,1)
    return x*env*vel*.5
def bell(note,vel=.2,L=6):
    f=hz(note); t=np.arange(int(L*R))/R
    return vel*np.minimum(t*300,1)*sum(a*np.sin(2*np.pi*f*r*t)*np.exp(-t*d) for r,a,d in ((1,1,.6),(2.01,.4,1),(2.76,.3,1.6),(5.4,.1,3)))
def reverb(x,sec=2.4,wet=.3):
    n=int(sec*R); ir=rng.standard_normal(n)*np.exp(-np.arange(n)/R*5.5/sec)
    F=np.fft.rfft(ir); fr=np.fft.rfftfreq(n,1/R); ir=np.fft.irfft(F/(1+(fr/1800)**2),n); ir/=np.sqrt((ir**2).sum())
    M=len(x)+n; w=np.fft.irfft(np.fft.rfft(x,M)*np.fft.rfft(ir,M),M)[:len(x)]
    return x*(1-wet)+w*wet
def radio(x):
    # radyo hoparlörü: dar bant, hafif perde salınımı, çok hafif çıtırtı
    n=len(x); t=np.arange(n)/R
    x=np.interp(t+.0011*np.sin(2*np.pi*.45*t)+.0002*np.sin(2*np.pi*3.7*t),t,x)
    F=np.fft.rfft(x); fr=np.fft.rfftfreq(n,1/R); hp=(fr/170)**2; hp=hp/(1+hp); x=np.fft.irfft(F*hp/(1+(fr/3300)**4),n)
    x/=np.quantile(np.abs(x),.999); x=np.tanh(x*1.1)*.62
    for _ in range(int(n/R*.8)):
        i=rng.integers(0,n-200); x[i:i+160]+=rng.uniform(.01,.03)*np.sin(np.arange(160)*rng.uniform(.3,.7))*np.exp(-np.arange(160)/25)
    f=int(1.5*R); x[:f]*=np.linspace(0,1,f); x[-f*2:]*=np.linspace(1,0,f*2)
    return x
def save(name,x):
    x=radio(x); w=wave.open(name+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*32000).astype('<i2').tobytes()); w.close()
    subprocess.run(['ffmpeg','-v','error','-y','-i',name+'.wav','-c:a','libvorbis','-q:a','3','-map_metadata','-1',name+'.ogg'],check=True)
    print(name,round(len(x)/R),'s rms',round(float(np.sqrt((x**2).mean())),3))

# 1 Satie, Gymnopedie No.1 (1888), açılış bölümü
B=.86; out=np.zeros(int((44*3*B+6)*R))
G=(['G2'],['B3','D4','F#4']); D=(['D2'],['A3','C#4','F#4'])
def sat(bar0,last=False):
    acc=[G,D]*8+[(['F#2'],['A3','C#4','F#4']),(['B1'],['B3','D4','F#4']),(['E2'],['G3','B3','E4']),(['E2'],['G3','B3','D4']),(['D2'],['A3','D4','F#4'])]
    mel={4:[(1,1,'F#5'),(2,1,'A5')],5:[(0,1,'G5'),(1,1,'F#5'),(2,1,'C#5')],6:[(0,1,'B4'),(1,1,'C#5'),(2,1,'D5')],7:[(0,3,'A4')],8:[(0,10,'F#4')]}
    mel.update({12:mel[4],13:mel[5],14:mel[6],15:mel[7],16:[(0,3,'C#5')],17:[(0,3,'F#5')],18:[(0,8,'E5')]})
    for b,(lo,ch) in enumerate(acc):
        at=(bar0+b)*3*B
        for n in lo: add(out,at,piano(m(n),3*B,.5))
        for n in ch: add(out,at+B+rng.uniform(0,.015),piano(m(n),2*B,.2))
        for s,l,n in mel.get(b,[]): add(out,at+s*B+rng.uniform(0,.02),piano(m(n),l*B,.5,1.15))
sat(0); sat(21)
add(out,42*3*B,sum(np.pad(piano(m(n),5,.35),(0,1))[:int(6*R)] for n in ('D2','A3','D4','F#4')))
save('gimnopedi',reverb(out))

# 2 Bach, Do majör prelüd BWV 846 (1722)
bars="""C4 E4 G4 C5 E5|C4 D4 A4 D5 F5|B3 D4 G4 D5 F5|C4 E4 G4 C5 E5|C4 E4 A4 E5 A5|C4 D4 F#4 A4 D5|B3 D4 G4 D5 G5|B3 C4 E4 G4 C5|A3 C4 E4 G4 C5|D3 A3 D4 F#4 C5|G3 B3 D4 G4 B4|G3 Bb3 E4 G4 C#5|F3 A3 D4 A4 D5|F3 Ab3 D4 F4 B4|E3 G3 C4 G4 C5|E3 F3 A3 C4 F4|D3 F3 A3 C4 F4|G2 D3 G3 B3 F4|C3 E3 G3 C4 E4|C3 G3 Bb3 C4 E4|F2 F3 A3 C4 E4|F#2 C3 A3 C4 Eb4|Ab2 F3 B3 C4 D4|G2 F3 G3 B3 D4|G2 E3 G3 C4 E4|G2 D3 G3 C4 F4|G2 D3 G3 B3 F4|G2 Eb3 A3 C4 F#4|G2 E3 G3 C4 G4|G2 D3 G3 C4 F4|G2 D3 G3 B3 F4|C2 C3 G3 Bb3 E4""".split('|')
S=.215; seq=[]
for b in bars:
    n=b.split(); seq+= [n[i] for i in (0,1,2,3,4,2,3,4)]*2
seq+="C2 C3 F3 A3 C4 F4 C4 A3 C4 A3 F3 A3 F3 D3 F3 D3".split()+"C2 B2 G4 B4 D5 F5 D5 B4 D5 B4 G4 B4 D4 F4 E4 D4".split()
out=np.zeros(int((len(seq)*S+8)*R)); at=0
for i,n in enumerate(seq):
    slow=1+max(0,(i-len(seq)+28)/28)*.5
    p=i%8; add(out,at+rng.uniform(0,.008),piano(m(n),S*(8 if p==0 else 7 if p==1 else 2.5),(.42 if p==0 else .3)+rng.uniform(-.03,.03),.95)); at+=S*slow
for n in ('C2','C3','E4','G4','C5'): add(out,at,piano(m(n),6,.35))
save('preludyum',reverb(out,2.2,.26))

# 3 Özgün: "Kuzey Vardiyası", yavaş minör vals (armonika, bas, yaylı)
B=.62; prog=['A','A','D','D','G','C','E','E','A','A','D','D','F','E','A','A']
ch={'A':('A2',['C4','E4']),'D':('D2',['F3','A3']),'G':('G2',['B3','D4']),'C':('C3',['E4','G4']),'E':('E2',['G#3','D4']),'F':('F2',['A3','C4'])}
mel="E5:3 C5:2 B4:1 D5:3 A4:3 B4:2 D5:1 C5:3 B4:2 A4:1 G#4:3 E4:2 A4:1 C5:3 F5:2 E5:1 D5:3 C5:1 B4:1 A4:1 B4:2 G#4:1 A4:6".split()
out=np.zeros(int((16*3*3*B+7)*R))
for r in range(3):
    for i,c in enumerate(prog):
        at=(r*16+i)*3*B; lo,hi=ch[c]; add(out,at,piano(m(lo),2.5*B,.55,.8))
        for k in (1,2):
            for n in hi: add(out,at+k*B,piano(m(n),.7*B,.17,.9))
        if r>0:
            for n in hi: add(out,at,pad(m(n),3*B,.12,4,.5))
    if r!=1 or True:
        at=r*48*B
        for s in mel:
            n,l=s.split(':'); l=int(l)*B
            if r==1: add(out,at,piano(m(n)+12,l,.28,.8)); add(out,at,pad(m(n),l,.22,5,.3))
            else: add(out,at+.02,reed(m(n)-(0 if r else 0),l*.95,.3))
            at+=l
save('kuzey_vardiyasi',reverb(out,2.6,.3))

# 4 Özgün: "Boş Peron", atmosfer: ağır akor örtüsü, uzak çanlar
chords=[['D2','A2','F3','C4'],['Bb1','F2','D3','A3'],['G2','D3','Bb3','F4'],['A1','E2','C#3','G3']]*2+[['D2','A2','E3','F3']]
L=11.5; out=np.zeros(int((len(chords)*L+7)*R))
for i,c in enumerate(chords):
    for j,n in enumerate(c): add(out,i*L,pad(m(n),L,.3-.03*j,6 if j<2 else 3,4,.003))
    for k in range(3): add(out,i*L+rng.uniform(1,L-1),bell(m(['D5','F5','A5','C5','E5'][rng.integers(5)]),.09))
save('bos_peron',reverb(out,4,.5))

# 5 Özgün: "Gece Sevkiyatı", yavaş analog dizi
B=.3; roots=['E2','E2','C2','C2','A1','A1','B1','B1']*2; pat=[0,7,12,15,12,7,10,7]
minor={'E2':1,'A1':1,'B1':1,'C2':0}
out=np.zeros(int((len(roots)*16*B+7)*R))
def pluck(n,v,cut):
    f=hz(n); t=np.arange(int(.9*R))/R
    return v*np.minimum(t*200,1)*sum(np.sin(2*np.pi*f*k*t)/k*np.exp(-t*(3+k*(3.2-2.2*cut))) for k in range(1,9))
for i,r in enumerate(roots):
    for s in range(16):
        iv=pat[s%8]; iv=16 if iv==15 and not minor[r] else iv; iv=11 if iv==10 and not minor[r] else iv
        add(out,(i*16+s)*B,pluck(m(r)+12+iv,.2,.5+.45*np.sin(i/len(roots)*np.pi)))
    for n in (0,7,12): add(out,i*16*B,pad(m(r)+n,16*B,.22,4,1.2))
lead=[('B4',0,8),('G4',8,8),('A4',16,12),('G4',28,4),('E4',32,16),('F#4',48,16)]
for rep in (0,1):
    for n,s,l in lead: add(out,(rep*128+64+s)*B if rep==0 else (128+s*2)*B, pad(m(n)+(0 if rep==0 else 12),l*B*(1+rep),.26,3,.7,.006))
save('gece_sevkiyati',reverb(out,3,.32))

# İstasyon arama: alçak bant cızırtı ve ıslık
t=np.arange(int(2.2*R))/R; x=rng.standard_normal(len(t)); F=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/R)
x=np.fft.irfft(F*(fr/400)/(1+(fr/900)**4),len(x)); x/=np.abs(x).max()
x*=.16*(.35+.65*(np.sin(2*np.pi*1.3*t)**2))
f=700+500*np.sin(2*np.pi*.55*t+1)+180*np.sin(2*np.pi*1.7*t); x+=.10*np.sin(2*np.pi*np.cumsum(f)/R)*np.sin(np.pi*t/2.2)**2
for _ in range(16):
    i=rng.integers(0,len(x)-400); x[i:i+300]+=.2*np.sin(np.arange(300)*rng.uniform(.1,.4))*np.exp(-np.arange(300)/40)
x*=np.minimum(t*20,1)*np.minimum((2.2-t)*3,1)
w=wave.open('ayar.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*30000).clip(-32000,32000).astype('<i2').tobytes()); w.close()
subprocess.run(['ffmpeg','-v','error','-y','-i','ayar.wav','-c:a','libvorbis','-q:a','3','ayar.ogg'],check=True)
