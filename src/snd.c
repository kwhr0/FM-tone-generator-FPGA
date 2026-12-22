#include "snd.h"
#include "base.h"

#define STEREO		0
#define OP_N		8

#if TEST
#define CADR		4
#define CH_N		4
#else
#define CADR		64
#define CH_N		64
#endif

// mask of Tone.flags
#define MASK_SS		16
#define MASK_PERC	8
#define MASK_NZ		4
#define MASK_FZ		2

enum {
	HLD, RE2, RE1, SUS, DE2, DE1, AT2, AT1,
	_8, _9, RL, _B, SL, DL, TL, AL,
	PHASE,
	COUNT = 0x18, DELTA, FVOL, PGPRM, CHVOL
};

typedef struct {
	u16 mul, ml;
	u8 mon, vs, ph; s8 det; // +0x04
	u8 at1, at2, dt1, dt2;  // +0x08
	u8 s, rt1, rt2, ht;     // +0x0c
	u8 al, tl, dl, sl;      // +0x10
	u8 rl, _1, _2, _3;      // +0x14
} Param;

typedef struct {
	u8 flags, con, on, sn;
	u32 lfo;
	u8 sc[4];
	Param param[];
} Tone;

typedef struct {
	u16 mul;
	u8 vs;
	s8 det;
} Operator;

typedef struct Channel {
	struct Channel *next;
	u16 adr;
	u16 base, id, pr;
	s16 bend;
	u8 velo, prog, note, wait, pan, volex, on, perc, con;
	Operator op[OP_N];
} Channel;

extern u32 gDeltaTable[];
extern u8 gToneSet[];

static Channel sChannel[CH_N];
static Channel *sFreeCh, *sFreeChTail, *sActiveCh;
static u8 sChMax;

static void start(void) {
	FM(CADR << 8) = 1;
}

static void stop(void) {
	FM(CADR << 8) = 0;
	while (fm_busy())
		;
}

static void ChannelOff(Channel *ch) {
	u16 adr = ch->adr;
	u8 i;
	for (i = 0; i < OP_N; i++, adr += 0x20)
		FM(adr + PHASE) = 2;
}

void SndOffAll(void) {
	u8 i, j;
	u16 adr = 0;
	for (i = 0; i < CH_N; i++) {
		for (j = 0; j < OP_N; j++) {
			FM(adr + PHASE) = 2;
			adr += 0x20;
		}
	}
	start();
}

static void ChannelForce(Channel *ch) {
	u16 adr = ch->adr;
	u8 i;
	for (i = 0; i < OP_N; i++) {
		FM(adr + PHASE) = 1;
		FM(adr + RE2) = 0xff;
		adr += 0x20;
	}
}

static void ChannelVolume(Channel *ch) {
#if STEREO
	u16 chvol = (u16)(0x7f - ch->pan) << 8 | ch->pan;
#else
	u16 chvol = 0x4040;
#endif
	FM(ch->adr + CHVOL) = chvol;
}

static u32 CalcDelta(Operator *op, u16 notebend) {
	u32 t;
	u16 note;
	notebend += op->det;
	note = notebend >> 7;
	if (note > 510) note = 510;
	notebend &= 127;
	int icoef = notebend << 1;
	t = (0x100 - icoef) * gDeltaTable[note] + icoef * gDeltaTable[note + 1] >> 8;
	return (t >> 1) * (u32)op->mul >> 8;
}

static u16 CalcFVol(Channel *ch, Operator *op, u8 con) {
	u16 fvol = 0x1fff - (ch->velo << 5) - (ch->volex << 4) >> 1; // 12bit
	if (!(con & 1)) fvol = (u32)fvol * op->vs >> 7; // 13bit
	return fvol;
}

#define interp(m)	((0x100 - t1) * param[0].m + t1 * param[1].m >> 8)

static void ChannelOn(Channel *ch) {
	Tone *tone;
	Param *param;
	Operator *op;
	s16 bend;
	u16 t0, t1, adr = ch->adr;
	u8 i, opN, flags, con, sN, paramsize, note = ch->note;
	u8 *sc;
	u16 *toneset = (u16 *)&gToneSet[4];
	toneset += *toneset >> 1;
	tone = (Tone *)((u8 *)toneset + toneset[ch->prog]);
	param = tone->param;
	bend = ch->bend;
	opN = tone->on;
	ch->con = con = tone->con;
	paramsize = tone->sn ? tone->sn : 1;
	flags = tone->flags;
	if (opN > OP_N) opN = OP_N;
	ch->on = opN;
	t1 = 0;
	sc = tone->sc;
	sN = tone->sn;
	if (sN) {
		u8 i;
		for (i = 0; i < sN && note >= sc[i]; i++)
			;
		if (i < sN) {
			if (i) {
				param += i - 1;
				t1 = ((note - sc[i - 1]) << 8) / (sc[i] - sc[i - 1]);
			}
		}
		else param += sN - 1;
	}
	t0 = 0x100 - t1;
	ch->base = flags & MASK_SS ? note + 60 << 7 : note << 8;
	op = ch->op;
	for (i = 0; i < opN; i++) {
		u32 pgprm;
		FM(adr + AT1) = interp(at1);
		FM(adr + AT2) = interp(at2);
		FM(adr + DE1) = interp(dt1);
		FM(adr + DE2) = interp(dt2);
		FM(adr + SUS) = interp(s);
		FM(adr + RE1) = interp(rt1);
		FM(adr + RE2) = interp(rt2);
		FM(adr + HLD) = interp(ht);
		FM(adr + AL) = interp(al);
		FM(adr + TL) = interp(tl);
		FM(adr + DL) = interp(dl);
		FM(adr + SL) = interp(sl);
		FM(adr + _B) = 0;
		FM(adr + RL) = interp(rl);
		FM(adr + _9) = 0;
		FM(adr + _8) = 0xff;
		FM(adr + COUNT) = interp(ph);
		op->vs = interp(vs);
		op->det = interp(det);
		pgprm = con & 1;
		if (pgprm) pgprm |= flags & (MASK_FZ | MASK_NZ);
		pgprm = pgprm << 8 | param->mon;
		pgprm = pgprm << 16 | interp(ml) & 0xffff;
		FM(adr + PGPRM) = pgprm;
		FM(adr + FVOL) = CalcFVol(ch, op, con);
		op->mul = interp(mul);
		// after setting det and mul
		FM(adr + DELTA) = CalcDelta(op, ch->base + bend);
		FM(adr + PHASE) = 8;
		adr += 0x20;
		op++;
		con >>= 1;
		flags &= ~MASK_NZ; // noise is first operator only
		param += paramsize;
	}
	ChannelVolume(ch);
#if TEST
	printf("MARK\n");
#endif
}

void SndKeyOn(u8 prog, u8 note, u8 velo, u8 volex, u8 pan, s16 bend, u16 id) {
	Channel *t0, *t1, *t2;
	u32 pr;
	u16 *toneset = (u16 *)&gToneSet[4];
	if ((id & 0xff) == 9) {
		const u8 DMIN = 35, DMAX = 81; // hard coded
		if (note < DMIN || note > DMAX) return;
		u32 *drumset = (u32 *)(toneset + (toneset[1] >> 1));
		u32 d = drumset[note - DMIN];
		if (!d) return;
		prog = d & 0xff;
		note = d >> 8 & 0x7f;
		pan = d >> 16 & 0x7f;
	}
	for (t0 = sActiveCh, t1 = (Channel *)&sActiveCh; t0 && t0->id != id; t1 = t0, t0 = t0->next) 
		;
	if (t0) {
		t2 = t0->next;
		t1->next = t2;
	}
	else if (t0 = sFreeCh) {
		t1 = t0->next;
		sFreeCh = t1;
		if (!t1) sFreeChTail = 0;
	}
	else {
		t0 = sActiveCh;
		if (!t0) return;
		t1 = t0->next;
		sActiveCh = t1;
	}
	pr = velo * volex;
	for (t2 = sActiveCh, t1 = (Channel *)&sActiveCh; t2 && t2->pr <= pr; t1 = t2, t2 = t2->next) 
		;
	t1->next = t0;
	t0->next = t2;
	t0->pr = pr;
	t0->bend = bend;
	t0->pan = pan;
	t0->id = id;
	t0->volex = volex;
	t0->velo = velo;
	t0->note = note;
	t0->prog = prog;
	t0->wait = 2;
	toneset += *toneset >> 1;
	Tone *tone = (Tone *)((u8 *)toneset + toneset[prog]);
	// set here to be not cleared by SndKeyOff() if MASK_PERC
	t0->perc = tone->flags & MASK_PERC;
	ChannelForce(t0);
}

void SndKeyOff(u16 id) {
	Channel *p, *p0;
	for (p = sActiveCh, p0 = (Channel *)&sActiveCh; p && p->id != id; p0 = p, p = p->next) 
		;
	if (p && !p->perc) {
		p0->next = p->next;
		p->next = 0;
		if (sFreeChTail) sFreeChTail->next = p;
		sFreeChTail = p;
		if (!sFreeCh) sFreeCh = p;
		ChannelOff(p);
	}
}

void SndVolex(u8 id_low, u8 volex, u8 pan) {
	Channel *p;
	for (p = sActiveCh; p; p = p->next) 
		if ((p->id & 0xff) == id_low) {
			Operator *op = p->op;
			u8 opN = p->on, con = p->con;
			u16 adr = p->adr;
			p->volex = volex;
			p->pan = pan;
			do {
				FM(adr + FVOL) = CalcFVol(p, op++, con);
				adr += 0x20;
				con >>= 1;
			} while (--opN);
			ChannelVolume(p);
		}
}

void SndBend(u8 id_low, s16 bend) {
	Channel *p;
	bend <<= 1;
	for (p = sActiveCh; p; p = p->next) 
		if (!p->wait && (p->id & 0xff) == id_low) {
			Operator *op = p->op;
			u16 adr = p->adr;
			u8 opN = p->on;
			do {
				FM(adr + DELTA) = CalcDelta(op, p->base + bend);
				op++;
				adr += 0x20;
			} while (--opN);
		}
}

void SndInit(void) {
	Channel *p = sChannel;
	u16 adr = 0;
	sFreeCh = p;
	for (; p < &sChannel[CH_N]; p++) {
		p->next = p + 1;
		p->adr = adr;
		adr += 0x100;
	}
	sFreeChTail = --p;
	sActiveCh = p->next = 0;
	stop();
	sChMax = 0;
}

u8 SndUpdate(void) {
	u8 r, i = 0;
	Channel *p;
	for (p = sActiveCh; p; p = p->next) {
		if (p->wait && !--p->wait) ChannelOn(p);
		i++;
	}
#ifdef CHMAX
	if (sChMax < i) {
		sChMax = i;
		printf("ChMax=%d\n", sChMax);
	}
#endif
	start();
	r = waitVSync(1);
	stop();
	return r;
}

#if TEST
void SndTest(void) {
	Channel *p;
	stop();
	for (p = sActiveCh; p; p = p->next) 
		if (p->wait) {
			p->wait = 0;
			ChannelOn(p);
		}
	start();
	while (1)
		;
}
#endif
