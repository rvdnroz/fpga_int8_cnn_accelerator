`timescale 1ns/1ps
module ip3_tb;
    reg clk = 0;
    reg reset, clear, enable;
    reg signed [7:0] activation, weight;
    reg signed [31:0] bias, expected_acc;
    wire signed [31:0] acc;
    reg signed [31:0] value, multiplier;
    reg [5:0] shift;
    reg signed [7:0] expected_q, expected_relu;
    wire signed [7:0] q, relu_q;
    integer fd, nmac, nrq, i, fields;

    mac_unit mac(clk, reset, clear, enable, activation, weight, bias, acc);
    requantize rq(value, multiplier, shift, q, relu_q);

    initial begin
        fd = $fopen("counts.txt", "r");
        if (!fd) $finish;
        fields = $fscanf(fd, "%d %d", nmac, nrq);
        $fclose(fd);
        if (fields != 2 || nmac < 65536 || nrq < 4096) $finish;
        fd = $fopen("mac.txt", "r");
        if (!fd) $finish;
        for (i = 1; i <= nmac; i = i + 1) begin
            fields = $fscanf(fd, "%d %d %d %d %d %d %d", reset, clear,
                             enable, activation, weight, bias, expected_acc);
            if (fields != 7) $finish;
            #5 clk = 1;
            #5 clk = 0;
            if (acc !== expected_acc) begin
                $display("MAC case %d expected %d got %d", i, expected_acc, acc);
                $finish;
            end
        end
        $fclose(fd);
        fd = $fopen("requant.txt", "r");
        if (!fd) $finish;
        for (i = 1; i <= nrq; i = i + 1) begin
            fields = $fscanf(fd, "%d %d %d %d %d", value, multiplier, shift,
                             expected_q, expected_relu);
            if (fields != 5) $finish;
            #1;
            if (q !== expected_q || relu_q !== expected_relu) begin
                $display("RQ case %d expected %d/%d got %d/%d", i,
                         expected_q, expected_relu, q, relu_q);
                $finish;
            end
        end
        $fclose(fd);
        $display("MAC=%0d RQ=%0d mismatches=0", nmac, nrq);
        $display("IP3_PASS");
        $finish;
    end
endmodule
