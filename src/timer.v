module timer #(parameter CLK = 27000000, TIME = 0.016666)(clk, intreq, intack);
input clk, intack;
output reg intreq;

localparam N = TIME / (1.0 / $itor(CLK));

reg [19:0] cnt = 0;

always @(posedge clk) begin
	if (|cnt) cnt <= cnt - 1'b1;
	else cnt <= N - 1'b1;
	if (cnt == 1) intreq <= 1;
	else if (intack) intreq <= 0;
end

endmodule
