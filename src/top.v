module top(I_clk, cs, sclk, miso, mosi, uart_rx, uart_tx,
	bclk, lrclk, sout, pa_en);
input I_clk, miso, uart_rx;
output cs, sclk, mosi, uart_tx, bclk, lrclk, sout, pa_en;

wire [31:2] pc, adr;
wire [31:0] data_out;
wire [3:0] rd, wr;

reg [31:0] text0[0:'hfff]; // 16kB
reg [31:0] text1[0:'h1ff]; // 2kB
initial $readmemh("text0.mem", text0);
initial $readmemh("text1.mem", text1);
reg [31:0] insn;
always @(posedge clk)
	insn <= pc[14] ? text1[pc[10:2]] : text0[pc[13:2]];

wire is_fm = adr[19:18] == 2'b10;
wire is_io = adr[19:18] == 2'b11;
wire en0 = adr[19:18] == 2'b01;

// data 64kB
wire [7:0] d00, d01, d02, d03;
ram #(.MSB(13), .FILE("data00.mem")) ram00(.clk(clk), .ad(adr[15:2]), .din(data_out[7:0]), .dout(d00), .wre(wr[0] & en0));
ram #(.MSB(13), .FILE("data01.mem")) ram01(.clk(clk), .ad(adr[15:2]), .din(data_out[15:8]), .dout(d01), .wre(wr[1] & en0));
ram #(.MSB(13), .FILE("data02.mem")) ram02(.clk(clk), .ad(adr[15:2]), .din(data_out[23:16]), .dout(d02), .wre(wr[2] & en0));
ram #(.MSB(13), .FILE("data03.mem")) ram03(.clk(clk), .ad(adr[15:2]), .din(data_out[31:24]), .dout(d03), .wre(wr[3] & en0));

reg clr_empty, underflow;
always @(posedge clk) begin
	clr_empty <= rd[3] & is_io & ~adr[2];
	if (clr_empty) underflow <= 0;
	else if (empty) underflow <= 1;
end

wire [7:0] rx_data, spi_data;
wire [31:0] data_in = is_io ? 
	{ 7'b0, underflow, 4'b0, fm_busy, spi_busy, rx_valid, tx_rdy, spi_data, rx_data } :
	{ d03, d02, d01, d00 };

kp32i kp32i(.clk(clk), .reset(~rst_n), .pc_out(pc), .insn_in(insn),
	.adr_out(adr), .data_in(data_in), .data_out(data_out), .rd(rd), .wr(wr),
	.intreq(intreq), .intack(intack));

pll pll(.clkin(I_clk), .mdclk(I_clk), .clkout0(clk), .clkout1(fmclk), .lock(lock));
reg [17:0] lockcnt = 0;
assign rst_n = lockcnt[17]; // >2mS
always @(posedge clk)
	if (~lock) lockcnt <= 0;
	else if (~rst_n) lockcnt <= lockcnt + 1'b1;

reg [15:0] fmadr = 0;
reg [31:0] fmdata = 0;
reg [2:0] vol = 0;
reg wr_fm, wr_vol, cs;
always @(posedge clk) begin
	if (|wr) begin
		if (is_fm) begin
			fmadr <= adr[17:2];
			fmdata <= data_out;
			wr_fm <= 1;
		end
		if (is_io & adr[2]) begin
			if (wr[0]) cs <= data_out[0];
			if (wr[1]) begin
				vol <= data_out[10:8];
				wr_vol <= 1;
			end
		end
	end
	else begin
		wr_fm <= 0;
		wr_vol <= 0;
	end
end

localparam SYSCLK = 50000000; // SPI: 25MHz
localparam FMCLK  = 120000000;

spi #(.CLK(SYSCLK)) spi(.clk(clk), .wr(wr[1] & is_io & ~adr[2]),
	.data_in(data_out[15:8]), .data_out(spi_data), .fast(~cs),
	.mosi(mosi), .sclk(sclk), .miso(miso), .busy(spi_busy));

timer #(.CLK(SYSCLK))
	timer(.clk(clk), .intreq(intreq), .intack(intack));

rx #(.CLK(SYSCLK)) rx(.clk(clk), .rd(rd[0] & is_io & ~adr[2]), .data(rx_data), .valid(rx_valid), .pin(uart_rx));

tx #(.CLK(SYSCLK)) tx(.clk(clk), .reset(~rst_n), .stb(wr[0] & is_io & ~adr[2]), .data(data_out[7:0]), .rdy(tx_rdy), .pin(uart_tx));

wire [23:0] fm_l, fm_r, snd_l, snd_r;
reg [2:0] wr_fm_s, wr_vol_s;
always @(posedge fmclk) begin
	wr_fm_s <= { wr_fm_s[1:0], wr_fm };
	wr_vol_s <= { wr_vol_s[1:0], wr_vol };
end
fm8 fm8(.clk(fmclk), .clken(~full), .adr(fmadr), .data(fmdata),
	.wr(wr_fm_s[2:1] == 2'b01), .run(fm_busy), .snd_l(fm_l), .snd_r(fm_r), .snd_wr(snd_wr));

fifo fifo(.clk(fmclk), .rd(read), .wr(snd_wr), .din({ fm_l, fm_r }), .dout({ snd_l, snd_r }), .empty(empty), .almost_full(full));

wire [31:0] snd_l32, snd_r32;
volume volume(.clk(fmclk), .wr(wr_vol_s[2:1] == 2'b01), .data(vol),
	.l_in(snd_l), .r_in(snd_r), .l_out(snd_l32), .r_out(snd_r32));

i2s #(.CLK(FMCLK)) i2s(.clk(fmclk), .read(read),
	.sound_l(snd_l32), .sound_r(snd_r32),
	.bclk(bclk), .lrclk(lrclk), .sout(sout));

assign pa_en = 1;

endmodule
