`timescale 1ns/1ps
module ip8_tb;
    reg clk=0, reset_n=0, rx=1;
    wire tx;
    always #5 clk=~clk;
    tang_top dut(clk,reset_n,rx,tx);
    integer f, k, i, j, nt, nr, value, starts=0;
    reg [7:0] actual;
    always @(posedge clk) if (dut.start) starts=starts+1;
    task fail;
        begin
            $display("FAIL case=%d byte=%d expected=%d actual=%d starts=%d",k,i,value,actual,starts);
            $finish;
        end
    endtask
    // Independent host clock, 234.375 FPGA periods per bit.
    task send_byte;
        input [7:0] octet;
        integer bitno;
        begin
            rx=0; #2343.75;
            for (bitno=0;bitno<8;bitno=bitno+1) begin
                rx=octet[bitno]; #2343.75;
            end
            rx=1; #2343.75;
        end
    endtask
    reg [7:0] stream[0:803];
    initial begin
        #70000000;
        fail;
    end
    initial begin
        f=$fopen("packets.txt","r");
        repeat(10) @(negedge clk);
        reset_n=1;
        repeat(10) @(negedge clk);
        for (k=0;k<6;k=k+1) begin
            if ($fscanf(f,"%d %d",nt,nr)!=2) fail;
            for (j=0;j<nt;j=j+1)
                if ($fscanf(f,"%d",stream[j])!=1) fail;
            fork
                begin
                    for (j=0;j<nt;j=j+1) send_byte(stream[j]);
                end
                begin
                    for (i=0;i<nr;i=i+1) begin
                        if ($fscanf(f,"%d",value)!=1) fail;
                        @(negedge tx);
                        #3515.625;
                        repeat(8) begin
                            actual={tx,actual[7:1]};
                            #2343.75;
                        end
                        if (tx!==1 || actual!==value) fail;
                    end
                end
            join
            #5000;
            if (starts!=(k<4 ? 0 : 1)) fail;
            $display("case=%d OK",k);
        end
        $display("IP8_PASS");
        $finish;
    end
endmodule
