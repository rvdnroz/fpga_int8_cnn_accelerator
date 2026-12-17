`timescale 1ns/1ps
module ip7_tb;
    reg clk=0, reset=1, start=0, iv=0, ready=0;
    reg signed [7:0] pixel;
    always #5 clk=~clk;
    wire ir, busy, done, error, valid;
    wire [319:0] logits;
    wire [3:0] prediction;
    wire [31:0] cycles;
    inference_ctrl dut(clk,reset,start,iv,ir,pixel,busy,done,error,
                       valid,ready,logits,prediction,cycles);
    integer f, frame, i, elapsed, stage, n, limit, a, q, winner;
    reg [319:0] expected;
    integer ref_acc[0:2703], ref_q[0:2703];
    integer width_out, expected_addr, z;
    task fail;
        begin
            $display("FAIL frame=%d phase=%d stage=%d index=%d cycles=%d acc=%d ref=%d data=%d ref=%d",
                     frame,dut.phase,stage,n,elapsed,dut.acc,a,dut.write_data,q);
            $finish;
        end
    endtask

    task load_frame;
        input dummy;
        begin
            for (i=0;i<784;i=i+1) begin
                if (i%113==0) begin
                    iv=0;
                    @(negedge clk);
                end
                if (ir!==1 || busy!==0 || error!==0 || done!==0) fail;
                if (dummy) pixel=1;
                else if ($fscanf(f,"%d",pixel)!=1) fail;
                iv=1;
                @(negedge clk);
            end
            iv=0;
            if (ir!==0) fail;
            start=1;
            @(negedge clk);
            start=0;
            if (busy!==1 || cycles!==0 || error!==0) fail;
        end
    endtask

    initial begin
        f=$fopen("frames.txt","r");
        @(negedge clk);
        reset=0;
        start=1;
        @(negedge clk);
        if (error!==1 || busy!==0) fail;
        start=0;
        load_frame(1);
        repeat (41) @(negedge clk);
        reset=1;
        @(negedge clk);
        if ({busy,valid,done,error,cycles}!==0) fail;
        reset=0;
        for (frame=0;frame<100;frame=frame+1) begin
            load_frame(0);
            elapsed=0; stage=1; n=0;
            while (done!==1) begin
                if (elapsed>80000 || busy!==1 || ir!==0 || valid!==0 ||
                    error!==(elapsed==21)) fail;
                start=elapsed==20;
                iv=elapsed==21;
                if (dut.write_en) begin
                    if (dut.phase!==stage) fail;
                    case (stage)
                        1: limit=2704;
                        2: limit=676;
                        3: limit=968;
                        4: limit=200;
                        default: fail;
                    endcase
                    if (n==0) begin
                        for (z=0;z<limit;z=z+1) begin
                            if (stage==1 || stage==3)
                                if ($fscanf(f,"%d",ref_acc[z])!=1) fail;
                            if ($fscanf(f,"%d",ref_q[z])!=1) fail;
                        end
                    end
                    expected_addr=n;
                    if (stage==1 || stage==3) begin
                        width_out=stage==1 ? 676 : 121;
                        z=stage==1 && dut.NUM_MAC>4 ? 4 : dut.NUM_MAC;
                        expected_addr=(n/(width_out*z)*z+n%z)*width_out+(n/z)%width_out;
                        a=ref_acc[expected_addr];
                        if (dut.acc!==a) fail;
                    end
                    q=ref_q[expected_addr];
                    if (dut.write_addr!==expected_addr || dut.write_data!==q) fail;
                    n=n+1;
                    if (n==limit) begin
                        stage=stage+1;
                        n=0;
                    end
                end
                elapsed=elapsed+1;
                @(negedge clk);
            end
            if (stage!=5 || cycles!==elapsed || valid!==1 || busy!==1 || error!==0) fail;
            for (i=0;i<10;i=i+1) begin
                if ($fscanf(f,"%d",a)!=1) fail;
                expected[32*i +: 32]=a;
            end
            if ($fscanf(f,"%d",winner)!=1) fail;
            if (logits!==expected || prediction!==winner) fail;
            repeat (3) begin
                @(negedge clk);
                if (logits!==expected || prediction!==winner || valid!==1 ||
                    done!==0 || cycles!==elapsed || busy!==1 || ir!==0) fail;
            end
            ready=1;
            @(negedge clk);
            ready=0;
            if (valid!==0 || busy!==0 || ir!==1) fail;
            if (frame%10==0) $display("frame=%d cycles=%d",frame,elapsed);
        end
        $fclose(f);
        $display("IP7_PASS");
        $finish;
    end
endmodule
