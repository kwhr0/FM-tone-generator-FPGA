module i2s #(parameter CLK = 3579545)
	(clk, read, sound_l, sound_r, bclk, lrclk, sout);
input clk;
input [31:0] sound_l, sound_r;
output read, bclk, lrclk, sout;

localparam FS = 96000;
localparam I2S_DIV = $ceil($itor(CLK) / (128 * FS));

reg [4:0] divcnt = 0;
reg [6:0] cnt = 0;
reg [31:0] data = 0;
reg read = 0;
assign bclk = cnt[0];
assign lrclk = cnt[6];
assign sout = data[31];

always @(posedge clk)
	if (|divcnt) begin
		divcnt <= divcnt - 1'b1;
		read <= 0;
	end
	else begin
		divcnt <= I2S_DIV - 1'b1;
		if (cnt[0])
			data <= |cnt[5:1] ? { data[30:0], 1'b0 } :
				lrclk ? sound_r : sound_l;
		cnt <= cnt + 1'b1;
		if (~|cnt) read <= 1;
	end

endmodule
