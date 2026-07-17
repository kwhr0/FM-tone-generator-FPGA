module fifo(clk, rd, wr, din, dout, empty, almost_full);
input clk, rd, wr;
input [47:0] din;
output empty, almost_full;
output reg [47:0] dout;

assign empty = ~|n;
assign almost_full = n >= 'h1f0;
assign full = &n;
wire wr_valid = wr & ~full;
wire rd_valid = rd & ~empty;

reg [47:0] mem[0:'h1ff];
reg [8:0] radr = 0, wadr = 0, n = 0;
always @(posedge clk) begin
	if (wr_valid) begin
		mem[wadr] <= din;
		wadr <= wadr + 1'b1;
	end
	if (rd_valid) begin
		dout <= mem[radr];
		radr <= radr + 1'b1;
	end
	if (wr_valid & ~rd_valid) n <= n + 1'b1;
	else if (~wr_valid & rd_valid) n <= n - 1'b1;
end

endmodule
