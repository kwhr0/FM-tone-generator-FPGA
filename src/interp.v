module interp(clk, s8ext, coef, wr1, wr2, din1, din2, dout);
input clk, s8ext, wr1, wr2;
input [23:0] din1, din2;
input [7:0] coef;
output [23:0] dout;

wire [23:0] d1 = { s8ext ? {16{ din1[7] }} : din1[23:8], din1[7:0] };
wire [23:0] d2 = { s8ext ? {16{ din2[7] }} : din2[23:8], din2[7:0] };
wire signed [23:0] d = wr1 ? d1 : d2;
wire [8:0] c = wr1 ? 9'h100 - coef : coef;
reg [31:0] q;
always @(posedge clk)
	if (wr1 | wr2) q <= (wr2 ? q : 0) + c * d;
assign dout = q[31:8];

endmodule
