`timescale 1ns/1ps
module Memory_Request_CDC_TB;
    reg slow=0,fast=0,rst_n=0;
    always #8.333 slow=~slow;
    initial begin #1.3; forever #4.545 fast=~fast; end
    reg valid=0;
    reg [56:0] request=0;
    wire ready,rsp,fast_valid;
    wire [31:0] response;
    wire [56:0] fast_request;
    reg fast_rsp=0,pending=0;
    reg [56:0] held=0;
    reg [31:0] fast_data=0;
    reg [3:0] delay_count=0;
    reg [7:0] throttle=0;
    integer accepts=0,replies=0,i;
    wire fast_ready = !pending && throttle[1:0]!=0;
    function [31:0] result;
        input [56:0] x;
        begin result=x[31:0]^{7'h35,x[56:32]}; end
    endfunction
    Memory_Request_CDC #(.REQ_WIDTH(57),.RSP_WIDTH(32)) dut
        (.slow_clk(slow),.fast_clk(fast),.rst_n(rst_n),
         .slow_valid(valid),.slow_ready(ready),.slow_request(request),
         .slow_rsp_valid(rsp),.slow_response(response),
         .fast_valid(fast_valid),.fast_ready(fast_ready),.fast_request(fast_request),
         .fast_rsp_valid(fast_rsp),.fast_response(fast_data));
    always @(posedge fast or negedge rst_n)
        begin
            if (!rst_n)
                begin pending<=0;fast_rsp<=0;held<=0;delay_count<=0;throttle<=0;accepts<=0;end
            else
                begin
                    throttle<=throttle+1'b1;
                    fast_rsp<=0;
                    if (fast_valid && fast_ready)
                        begin
                            pending<=1;held<=fast_request;delay_count<=fast_request[3:0];accepts<=accepts+1;
                        end
                    else if (pending)
                        begin
                            if (delay_count==0)
                                begin pending<=0;fast_rsp<=1;fast_data<=result(held);end
                            else delay_count<=delay_count-1'b1;
                        end
                end
        end
    always @(posedge slow or negedge rst_n)
        if (!rst_n) replies<=0;
        else if (rsp) replies<=replies+1;
    task issue;
        input [56:0] x;
        begin
            @(negedge slow);request=x;valid=1;
            begin : wait_req
                forever begin @(posedge slow);if(ready) disable wait_req;end
            end
            @(negedge slow);valid=0;
        end
    endtask
    task get_reply;
        input [56:0] x;
        begin : wait_reply
            forever begin @(posedge slow);if(rsp) begin
                if(response!==result(x)) $fatal(1,"FAIL_V541 CDC expected %h got %h",result(x),response);
                disable wait_reply;
            end end
        end
    endtask
    initial
        begin
            repeat(6) @(negedge slow);rst_n=1;
            // Reset com transacao aceita pelo dominio rapido, ainda pendente.
            issue(57'h123456789ABCDE_F);
            wait(pending); @(negedge fast);rst_n=0;
            repeat(8) @(negedge slow);rst_n=1;
            repeat(8) @(negedge slow);
            if(rsp || replies!=0 || accepts!=0) $fatal(1,"FAIL_V541 CDC stale response after reset");
            for(i=0;i<128;i=i+1)
                begin
                    issue(57'h155550000000000 ^ (57'h100100007*i));
                    get_reply(57'h155550000000000 ^ (57'h100100007*i));
                end
            repeat(8) @(negedge slow);
            if(accepts!=128 || replies!=128 || pending || rsp) $fatal(1,"FAIL_V541 CDC counts %d %d",accepts,replies);
            $display("PASS_REQUEST_CDC reset_inflight=OK transactions=128");$stop;
        end
    initial begin #1000000;$fatal(1,"FAIL_V541 CDC watchdog");end
endmodule
