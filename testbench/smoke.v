`timescale 1ns/1ps
module smoke;
    reg clk = 0;
    reg [3:0] count = 0;
    always #5 clk = ~clk;
    always @(posedge clk) count <= count + 1'b1;
    initial begin
        #40;
        if (count !== 4'd4) $display("SMOKE_FAIL");
        else $display("SMOKE_PASS");
        $finish;
    end
endmodule
