module top(I_clk, cs, sclk, miso, mosi, pa_en, bclk, lrclk, sout, uart_rx, uart_tx);
input I_clk, miso, uart_rx;
output cs, sclk, mosi, pa_en, bclk, lrclk, sout, uart_tx;

function [7:0] sel4x8;
	input [1:0] sel;
	input [31:0] a;
	begin
		case (sel)
			2'b00: sel4x8 = a[7:0];
			2'b01: sel4x8 = a[15:8];
			2'b10: sel4x8 = a[23:16];
			2'b11: sel4x8 = a[31:24];
		endcase
	end
endfunction

wire [15:0] pc, adr, data_out;

wire [13:0] iadr = pc[15:2];
wire [13:0] iadr1 = pc[1] ? iadr + 1'b1 : iadr;
wire [31:0] insn;

wire [13:0] dadr = adr[15:2];
wire [13:0] dadr1 = &adr[1:0] ? dadr + 1'b1 : dadr;

wire wr_l, wr_u;
wire we0 = wr_u & adr[1:0] == 2'b00 | wr_l & adr[1:0] == 2'b11;
wire we1 = wr_u & adr[1:0] == 2'b01 | wr_l & adr[1:0] == 2'b00;
wire we2 = wr_u & adr[1:0] == 2'b10 | wr_l & adr[1:0] == 2'b01;
wire we3 = wr_u & adr[1:0] == 2'b11 | wr_l & adr[1:0] == 2'b10;

wire [7:0] dl = data_out[7:0], du = data_out[15:8];
wire [7:0] ramd0, ramd1, ramd2, ramd3;

reg [15:0] sel_adr;
always @(posedge clk)
	sel_adr <= adr;

wire [7:0] rx_data, spi_data;
wire [7:0] pdata = sel_adr[2] ?
	sel_adr[0] ? spi_data : rx_data :
	{ 3'b0, spi_busy, rx_valid, 1'b0, tx_rdy, busy };
wire [15:0] data_in = {
	sel_adr[15:4] == 'hffe ? pdata :
	sel_adr == 'hfff0 ? interp_out[7:0] :
	sel_adr == 'hfff1 ? interp_out[15:8] :
	sel_adr == 'hfff2 ? interp_out[23:16] :
	sel4x8(sel_adr, { ramd3, ramd2, ramd1, ramd0 }),
	sel4x8(sel_adr, { ramd0, ramd3, ramd2, ramd1 })
};

ram #(.FILE("ram0.mem"))
	ram0(.clk(clk), .ada(iadr1), .douta(insn[7:0]),
	.adb(dadr1), .dinb(adr[0] ? dl : du), .doutb(ramd0), .wreb(we0));
ram #(.FILE("ram1.mem"))
	ram1(.clk(clk), .ada(iadr1), .douta(insn[15:8]),
	.adb(dadr),  .dinb(adr[0] ? du : dl), .doutb(ramd1), .wreb(we1));
ram #(.FILE("ram2.mem"))
	ram2(.clk(clk), .ada(iadr), .douta(insn[23:16]),
	.adb(dadr),  .dinb(adr[0] ? dl : du), .doutb(ramd2), .wreb(we2));
ram #(.FILE("ram3.mem"))
	ram3(.clk(clk), .ada(iadr), .douta(insn[31:24]),
	.adb(dadr),  .dinb(adr[0] ? du : dl), .doutb(ramd3), .wreb(we3));

f6800wide f6800wide(.clk(clk), .reset(~rst_n),
	.rd_l(), .rd_u(rd_u), .wr_l(wr_l), .wr_u(wr_u),
	.pc_out(pc), .insn_in(insn),
	.adr_out(adr), .data_in(data_in), .data_out(data_out),
	.intreq(intreq), .intack(intack), .nmireq(1'b0), .nmiack());

pll pll(.clkin(I_clk), .mdclk(I_clk), .clkout0(clk), .clkout1(fmclk), .lock(lock));
reg [17:0] lockcnt = 0;
assign rst_n = lockcnt[17]; // >2mS
always @(posedge clk)
	if (~lock) lockcnt <= 0;
	else if (~rst_n) lockcnt <= lockcnt + 1'b1;

reg [15:0] fmadr = 0;
reg [31:0] fmdata = 0;
reg [23:0] interp_i1, interp_i2;
reg [7:0] interp_coef = 0;
reg wr_fm, wr_vol, cs, interp_wr1, interp_wr2, interp_s8ext;
always @(posedge clk) begin
	if (wr_u) begin
		case (adr)
		//	'hffe0: $write("%c", data_out[15:8]);
			'hffe1: cs <= data_out[8];
			'hffe3: wr_vol <= 1;
			'hffec: fmadr[7:0] <= data_out[15:8];
			'hffed: fmadr[15:8] <= data_out[15:8];
			'hffe8: fmdata[7:0] <= data_out[15:8];
			'hffe9: fmdata[15:8] <= data_out[15:8];
			'hffea: fmdata[23:16] <= data_out[15:8];
			'hffeb: fmdata[31:24] <= data_out[15:8];
			'hffef: wr_fm <= 1;
			'hfff0: begin
				interp_i1[7:0] <= data_out[15:8];
				interp_wr1 <= 1;
			end
			'hfff1: interp_i1[15:8] <= data_out[15:8];
			'hfff2: interp_i1[23:16] <= data_out[15:8];
			'hfff3: begin
				interp_i2[7:0] <= data_out[15:8];
				interp_wr2 <= 1;
			end
			'hfff4: interp_i2[15:8] <= data_out[15:8];
			'hfff5: interp_i2[23:16] <= data_out[15:8];
			'hfff6: interp_coef <= data_out[15:8];
			'hfff7: interp_s8ext <= data_out[8];
		endcase
	end
	else begin
		wr_fm <= 0;
		wr_vol <= 0;
		interp_wr1 <= 0;
		interp_wr2 <= 0;
	end
end

wire [23:0] interp_out;
interp interp(.clk(clk), .s8ext(interp_s8ext), .coef(interp_coef),
	.wr1(interp_wr1), .wr2(interp_wr2), .din1(interp_i1), .din2(interp_i2),
	.dout(interp_out));

localparam SYSCLK = 40000000;
localparam FMCLK  = 120000000;

spi #(.CLK(SYSCLK)) spi(.clk(clk), .wr(wr_u & adr == 'hffe5),
	.data_in(data_out[15:8]), .data_out(spi_data), .fast(~cs),
	.mosi(mosi), .sclk(sclk), .miso(miso), .busy(spi_busy));

timer #(.CLK(SYSCLK))
	timer(.clk(clk), .intreq(intreq), .intack(intack));

rx #(.CLK(SYSCLK)) rx(.clk(clk), .rd(rd_u & adr == 'hffe4), .data(rx_data), .valid(rx_valid), .pin(uart_rx));

tx #(.CLK(SYSCLK)) tx(.clk(clk), .reset(~rst_n), .stb(wr_u & adr == 'hffe4), .data(data_out[15:8]), .rdy(tx_rdy), .pin(uart_tx));

wire [23:0] fm_l, fm_r, snd_l, snd_r;
reg [1:0] wr_fm_s, wr_vol_s;
always @(posedge clk) begin
	wr_fm_s <= { wr_fm_s[0], wr_fm };
	wr_vol_s <= { wr_vol_s[0], wr_vol };
end
fm8 fm8(.clk(fmclk), .clken(~full), .adr(fmadr), .data(fmdata),
	.wr(wr_fm_s[1]), .run(busy), .snd_l(fm_l), .snd_r(fm_r), .snd_wr(snd_wr));

fifo fifo(.clk(fmclk), .rd(read), .wr(snd_wr), .din({ fm_l, fm_r }), .dout({ snd_l, snd_r }), .empty(), .almost_full(full));

wire [31:0] snd_l32, snd_r32;
volume volume(.clk(fmclk), .wr(wr_vol_s[1]), .data(data_out[10:8]),
	.l_in(snd_l), .r_in(snd_r), .l_out(snd_l32), .r_out(snd_r32));

i2s #(.CLK(FMCLK)) i2s(.clk(fmclk), .read(read),
	.sound_l(snd_l32), .sound_r(snd_r32), .bclk(bclk), .lrclk(lrclk), .sout(sout));

assign pa_en = 1;

endmodule
