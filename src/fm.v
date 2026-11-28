// 8-operator FM tone generator
// Copyright 2026 © Yasuo Kuwahara

// MIT License

module fm8 #(parameter TEST = 0)
	(clk, clken, wr, adr, data, run, snd_l, snd_r, snd_wr);
input clk, clken, wr;
input [VLOG+8:0] adr;
input [31:0] data;
output reg [23:0] snd_l, snd_r;
output reg snd_wr;
output run;

localparam VLOG = TEST ? 2 : 6; // 4 / 64 voices
localparam SIN = 1;
localparam MODULATE = 1;
localparam ATT = TEST ? 0 : 4;
localparam ATT_NZ = 0;

integer i;

wire wr_cmd = wr & adr[VLOG+8];
wire [3:0] wr_dec = (wr & ~adr[VLOG+8]) << adr[4:3];

reg run = 0, stopreq = 0;
reg [3:0] dcnt;
reg [VLOG+2:0] opcnt[0:8];
always @(posedge clk)
	if (wr_cmd)
		if (data[0]) begin
			run <= 1;
			stopreq <= 0;
		end
		else stopreq <= 1;
	else if (stopreq & &opcnt[8]) begin
		run <= 0;
		stopreq <= 0;
	end
always @(posedge clk)
	if (~run) begin
		dcnt <= 8;
		for (i = 0; i <= 8; i = i + 1) opcnt[i] <= -i;
	end
	else if (clken) begin
		opcnt[0] <= opcnt[0] + 1'b1;
		for (i = 1; i <= 8; i = i + 1) opcnt[i] <= opcnt[i-1];
		if (|dcnt) dcnt <= dcnt - 1'b1;
	end
wire writeback = ~|dcnt;

//
// EG
//

// phase

localparam HLD = 8;
localparam AT1 = 7;
localparam AT2 = 6;
localparam DE1 = 5;
localparam DE2 = 4;
localparam SUS = 3;
localparam RE1 = 2;
localparam RE2 = 1;
localparam OFF = 0;

reg [3:0] phase_ram[0:(8<<VLOG)-1];
reg [3:0] phase[1:8];
reg [3:0] phase_next7, phase_next8;
always @(posedge clk)
	if (~run) begin
		if (wr_dec[2]) phase_ram[adr[VLOG+7:5]] <= data[3:0];
	end
	else if (clken) begin
		phase[1] <= phase_ram[opcnt[0]];
		for (i = 2; i <= 8; i = i + 1) phase[i] <= phase[i-1];
		phase_next7 <= phase[6] - (phase[6] != OFF & phase[6] != SUS & trans[6]);
		phase_next8 <= phase_next7;
		if (writeback) phase_ram[opcnt[8]] <= phase_next8;
	end

// rate and threshold

reg [15:0] ratetable[0:'hff];
initial $readmemh("ratetable", ratetable);

// adr of rate and th: voice:VLOGbit operator:3bit phase:3bit
reg [7:0] rate_ram[0:('h40<<VLOG)-1], th_ram[0:('h40<<VLOG)-1];
reg [7:0] rate2, th5;
reg [15:0] rate_o3;
always @(posedge clk)
	if (~run) begin
		if (wr_dec[0]) rate_ram[{ adr[VLOG+7:5], adr[2:0] }] <= data[7:0];
		if (wr_dec[1]) th_ram[{ adr[VLOG+7:5], adr[2:0] }] <= data[7:0];
	end
	else if (clken) begin
		rate2 <= rate_ram[{ opcnt[1], phase[1][2:0] }];
		rate_o3 <= ratetable[rate2];
		th5 <= th_ram[{ opcnt[4], phase[4][2:0] }];
	end

// level and output

reg [13:0] logtable[0:'h3ff];
initial $readmemh("logtable", logtable);

reg [20:0] level_ram[0:(8<<VLOG)-1];
reg [20:0] level2, level3, level4t;
reg [20:0] level_next[5:8];
reg level4c;
reg [5:3] atk;
reg [8:6] trans;
reg [12:0] fvol_ram[0:(8<<VLOG)-1];
reg [12:0] fvol3;
reg [13:0] eg3;
reg [14:0] eg_out4;
always @(posedge clk)
	if (~run) begin
		if (wr_dec[3] & adr[2:0] == 3'b010) fvol_ram[adr[VLOG+7:5]] <= data[12:0];
	end
	else if (clken) begin
		atk <= { atk[4:3], phase[2] >= AT2 };
		level2 <= level_ram[opcnt[1]];
		level3 <= level2;
		{ level4c, level4t } <= atk[3] ? level3 + rate_o3 : level3 - rate_o3;
		level_next[5] <= level4c ? {21{ atk[4] }} : level4t;
		for (i = 6; i <= 8; i = i + 1) level_next[i] <= level_next[i-1];
		trans <= { trans[7:6], atk[5] ? level_next[5][20:13] >= th5 : level_next[5][20:13] <= th5 };
		if (writeback) level_ram[opcnt[8]] <= phase[8] == HLD & trans[8] ? 0 : level_next[8];
		eg3 <= phase[2] != HLD ? logtable[level2[20:11]] : 'h3fff;
		fvol3 <= fvol_ram[opcnt[2]];
		eg_out4 <= eg3 + fvol3;
	end

//
// PG
//

// count

reg [21:0] count_ram[0:(8<<VLOG)-1];
reg [21:0] count[3:7];
reg [21:0] count_next8;
reg [20:0] delta_ram[0:(8<<VLOG)-1];
reg [20:0] delta7;
always @(posedge clk)
	if (~run) begin
		if (wr_dec[3] & ~|adr[2:1])
			if (adr[0]) delta_ram[adr[VLOG+7:5]] <= data[20:0];
			else count_ram[adr[VLOG+7:5]] <= { data[7:0], 14'b0 };
	end
	else if (clken) begin
		count[3] <= count_ram[opcnt[2]];
		for (i = 4; i <= 7; i = i + 1) count[i] <= count[i-1];
		delta7 <= delta_ram[opcnt[6]];
		count_next8 <= count[7] + delta7;
		if (writeback & phase[8] != HLD) count_ram[opcnt[8]] <= count_next8;
	end

// parameter

// bit position of pgprm
// [15:0] ml
// [23:16] modmask
localparam CARRIER = 24;
localparam FZ = 25;
localparam NZ = 26;

reg [26:0] pgprm_ram[0:(8<<VLOG)-1];
reg [26:0] pgprm[1:8];
always @(posedge clk)
	if (~run) begin
		if (wr_dec[3] & adr[2:0] == 3'b011) pgprm_ram[adr[VLOG+7:5]] <= data[26:0];
	end
	else if (clken) begin
		pgprm[1] <= pgprm_ram[opcnt[0]];
		for (i = 2; i <= 8; i = i + 1) pgprm[i] <= pgprm[i-1];
	end

// modulate

reg [14:0] vreg[0:7];
reg [14:0] vreg_d = 0;
reg [14:0] v1[0:7];
reg [14:0] vz2[0:7];
wire [15:0] m01_2 = vz2[0] + vz2[1];
wire [15:0] m23_2 = vz2[2] + vz2[3];
wire [15:0] m45_2 = vz2[4] + vz2[5];
wire [15:0] m67_2 = vz2[6] + vz2[7];
wire [16:0] m0123_2 = m01_2 + m23_2;
wire [16:0] m4567_2 = m45_2 + m67_2;
reg signed [17:0] mt3;
always @(posedge clk)
	if (run & clken) begin
		if (~|opcnt[0][2:0]) begin
			for (i = 0; i <= 6; i = i + 1) v1[i] <= vreg[i];
			v1[7] <= vreg_d;
		end
		for (i = 0; i <= 7; i = i + 1) vz2[i] <= pgprm[1][16+i] ? v1[i] : 0;
		mt3 <= m0123_2 + m4567_2;
	end
wire [33:0] mod3 = mt3 * pgprm[3][15:0];
wire [21:0] count_mod3 = MODULATE ? count[3] + mod3[21:0] : count[3];

// noise

reg [14:0] noise_sr = 1;
reg [10:0] noise[4:8];
reg [10:0] lastnoise[0:(8<<VLOG)-1];
reg [10:0] lastnoise3;
always @(posedge clk) begin
	noise_sr <= { noise_sr[13:0], noise_sr[14] ^ noise_sr[0] };
	noise[4] <= noise_sr[10:0];
	for (i = 5; i <= 8; i = i + 1) noise[i] <= noise[i-1];
	lastnoise3 <= lastnoise[opcnt[2]];
	if (writeback) lastnoise[opcnt[8]] <= noise[8];
end
wire [10:0] noise_hp3 = noise_sr[10:0] - lastnoise3;

// sin and fuzz

reg [13:0] logsintable[0:'h3ff];
initial $readmemh("logsintable", logsintable);
reg [13:0] powtable[0:'h3ff];
initial $readmemh("powtable", powtable);

reg [13:0] logsin4, lognoise4;
reg [6:4] vsign;
reg [13:0] pow5;
reg [5:0] shamt5;
reg [15:0] vabs6;
wire [9:0] ls_a3 = {10{ count_mod3[20] }} ^ count_mod3[19:10];
always @(posedge clk)
	if (run & clken) begin
		logsin4 <= SIN ? logsintable[ls_a3] : 'h400;
		lognoise4 <= logtable[noise_hp3[9:0]];
		vsign <= { vsign[5:4], pgprm[3][NZ] ? noise_hp3[10] : count_mod3[21] };
		pow5 <= powtable[pow_d4[9:0]];
		shamt5 <= pgprm[4][NZ] ? pow_d4[15:10] + ATT_NZ : pow_d4[15:10];
		vabs6 <= ~|shamt5[5:4] ? sft5 : 0;
	end
wire [15:0] pow_d4 = eg_out4 + (pgprm[4][NZ] ? lognoise4 : logsin4);
wire [15:0] sft5 = pow5 >> shamt5[3:0];
wire [14:0] fzabs6 = ~|vabs6[15:9] ? { vabs6[8:0], 1'b0 } + { vabs6[8:0], 2'b00 } : 'hc00;
wire [14:0] fz6 = vsign[6] ? -fzabs6 : fzabs6;
wire [14:0] value6 = vsign[6] ? -vabs6 : vabs6;
wire [14:0] vt6 = pgprm[6][FZ] ? fz6 : value6;

// writeback and pan

reg [14:0] value7, value8;
reg signed [14:0] vt7;
reg [15:0] chvol_ram[0:(1<<VLOG)-1];
reg signed [7:0] chvol_l7, chvol_r7;
reg [21:0] vl8, vr8;
reg [14:0] lastv[0:(8<<VLOG)-1];
wire [VLOG-1:0] nextvoice = opcnt[0][VLOG+2:3] + 1'b1;
always @(posedge clk)
	if (~run) begin
		if (wr_dec[3] & adr[2]) chvol_ram[adr[VLOG+7:8]] <= data[15:0];
	end
	else if (clken) begin
		value7 <= value6;
		value8 <= value7;
		vreg_d <= lastv[{ nextvoice, opcnt[0][2:0] }];
		vreg[opcnt[1][2:0]] <= vreg_d;
		if (writeback) lastv[opcnt[8][VLOG+2:0]] <= value8;
		vt7 <= vt6;
		{ chvol_l7, chvol_r7 } <= chvol_ram[opcnt[6][VLOG+2:3]];
		vl8 <= vt7 * chvol_l7;
		vr8 <= vt7 * chvol_r7;
	end

// accumulate and output

wire [VLOG+24:0] vl_ext = { {VLOG+3{ vl8[21] }}, vl8 };
wire [VLOG+24:0] vr_ext = { {VLOG+3{ vr8[21] }}, vr8 };
reg [VLOG+24:0] accl, accr;
always @(posedge clk)
	if (run & clken)
		if (~|opcnt[8]) begin
			snd_l <= ~accl[VLOG+24] & |accl[VLOG+23:ATT+23] ? 24'h7fffff :
				accl[VLOG+24] & ~&accl[VLOG+23:ATT+23] ? 24'h800000 :
				accl[ATT+23:ATT];
			snd_r <= ~accr[VLOG+24] & |accr[VLOG+23:ATT+23] ? 24'h7fffff :
				accr[VLOG+24] & ~&accr[VLOG+23:ATT+23] ? 24'h800000 :
				accr[ATT+23:ATT];
			snd_wr <= writeback;
			accl <= pgprm[8][CARRIER] ? vl_ext : 0;
			accr <= pgprm[8][CARRIER] ? vr_ext : 0;
		end
		else begin
			snd_wr <= 0;
			if (pgprm[8][CARRIER]) accl <= accl + vl_ext;
			if (pgprm[8][CARRIER]) accr <= accr + vr_ext;
		end

// for simulation

if (TEST) begin
	integer j;
	initial begin
		for (i = 0; i <= 7; i = i + 1) vreg[i] = 0;
		for (i = 0; i <= (1<<VLOG)-1; i = i + 1) chvol_ram[i] = 0;
		for (i = 0; i <= (8<<VLOG)-1; i = i + 1) begin
			phase_ram[i] = 0;
			level_ram[i] = 0;
			count_ram[i] = 0;
			delta_ram[i] = 0;
			fvol_ram[i] = 0;
			pgprm_ram[i] = 0;
			lastv[i] = 0;
		end
		for (i = 0; i <= ('h40<<VLOG)-1; i = i + 1) begin
			rate_ram[i] = 0;
			th_ram[i] = 0;
		end
	end
end

wire [5:0] opnum = writeback ? opcnt[8] : 'o77;
initial $monitor("%o %x", opnum, value8);
endmodule
