`timescale 1ns/1ps
// Preparacao POR TRIANGULO: seis divisores dedicados, independentes.
// Captura area, F inicial alinhado a 4 pixels, dx, dy.
// alpha/beta: N=(-F)*65536, A=-area>0, q=floor(N/A), 0<=r<A.
module Triangle_Attribute_Setup #(parameter integer ALIGN_BITS=2, parameter integer VARIABLE_LATENCY=1)
    (
        input clk,
        input rst,
        input start,
        input valid_triangle,
        input signed [66:0] area_q32,
        input signed [66:0] f_start_bc,
        input signed [66:0] f_start_ca,
        input signed [66:0] step_x_bc,
        input signed [66:0] step_x_ca,
        input signed [66:0] step_y_bc,
        input signed [66:0] step_y_ca,
        input [ALIGN_BITS-1:0] align_pixels,
        output reg ready,
        output reg error,
        output reg [66:0] den,
        output reg signed [83:0] q0a,q0b,qxa,qxb,qya,qyb,
        output reg [66:0] r0a,r0b,rxa,rxb,rya,ryb
    );
        reg waiting;
        reg [1:0] prep_phase;
        reg signed [66:0] align_bc_q,align_ca_q,start_bc_q,start_ca_q,dx_bc_q,dx_ca_q,dy_bc_q,dy_ca_q;
        reg signed [66:0] f0_bc_q,f0_ca_q;
        reg [5:0] done_seen;
        wire accept = start && valid_triangle && (area_q32 < 67'sd0);
        function signed [66:0] align_offset;
        input signed [66:0] dx;
        input [ALIGN_BITS-1:0] count;
        reg [3:0] c;
        reg signed [66:0] p0,p1,p2,p3;
        integer i;
        begin
            if(ALIGN_BITS<=4)
            begin
                c=count;
                p0=c[0] ? dx : 67'sd0;
                p1=c[1] ? (dx<<<1) : 67'sd0;
                p2=c[2] ? (dx<<<2) : 67'sd0;
                p3=c[3] ? (dx<<<3) : 67'sd0;
                align_offset=(p0+p1)+(p2+p3);
            end
            else
            begin
                align_offset=0;
                for(i=0;i<ALIGN_BITS;i=i+1)
                    if(count[i]) align_offset=align_offset+(dx<<<i);
            end
        end
    endfunction
        wire signed [66:0] align_bc = align_offset(step_x_bc,align_pixels);
        wire signed [66:0] align_ca = align_offset(step_x_ca,align_pixels);
        wire signed [66:0] f0_bc = start_bc_q - align_bc_q;
        wire signed [66:0] f0_ca = start_ca_q - align_ca_q;
        wire [66:0] den_wire = -area_q32;
        wire signed [83:0] n0a = {{1{f0_bc_q[66]}},f0_bc_q,16'd0};
        wire signed [83:0] n0b = {{1{f0_ca_q[66]}},f0_ca_q,16'd0};
        wire signed [83:0] nxa = {{1{dx_bc_q[66]}},dx_bc_q,16'd0};
        wire signed [83:0] nxb = {{1{dx_ca_q[66]}},dx_ca_q,16'd0};
        wire signed [83:0] nya = {{1{dy_bc_q[66]}},dy_bc_q,16'd0};
        wire signed [83:0] nyb = {{1{dy_ca_q[66]}},dy_ca_q,16'd0};
        wire signed [83:0] qwire [0:5];
        wire [66:0] rwire [0:5];
        wire [5:0] donewire,errwire;
        genvar i;
        generate
            for(i=0;i<6;i=i+1)
            begin : Gen_Divide
                wire signed [83:0] num = (i==0) ? n0a :
                                          (i==1) ? n0b :
                                          (i==2) ? nxa :
                                          (i==3) ? nxb :
                                          (i==4) ? nya : nyb;
                Attribute_Step_Divider #(.VARIABLE_LATENCY(VARIABLE_LATENCY),.NEGATE_INPUT(1)) u_divider
                    (
                        .clk(clk),.rst(rst),.start(prep_phase==2'd2),
                        .numerator(num),.denominator(den),
                        .quotient(qwire[i]),.remainder(rwire[i]),
                        .busy(),.done(donewire[i]),.div_by_zero(errwire[i])
                    );
            end
        endgenerate
        always @(posedge clk or negedge rst)
        begin
            if (!rst)
            begin
                waiting <= 1'b0;
                prep_phase<=0;align_bc_q<=0;align_ca_q<=0;start_bc_q<=0;start_ca_q<=0;
                dx_bc_q<=0;dx_ca_q<=0;dy_bc_q<=0;dy_ca_q<=0;f0_bc_q<=0;f0_ca_q<=0;
                done_seen <= 6'd0;
                ready <= 1'b0;
                error <= 1'b0;
                den <= 67'd0;
                q0a<=0;q0b<=0;qxa<=0;qxb<=0;qya<=0;qyb<=0;
                r0a<=0;r0b<=0;rxa<=0;rxb<=0;rya<=0;ryb<=0;
            end
            else
            begin
                if (start)
                begin
                    ready <= 1'b0;
                    error <= !(valid_triangle && (area_q32 < 67'sd0));
                    waiting <= accept;
                    prep_phase <= accept ? 2'd1 : 2'd0;
                    align_bc_q<=align_bc;align_ca_q<=align_ca;start_bc_q<=f_start_bc;start_ca_q<=f_start_ca;
                    dx_bc_q<=step_x_bc;dx_ca_q<=step_x_ca;dy_bc_q<=step_y_bc;dy_ca_q<=step_y_ca;
                    done_seen <= 6'd0;
                    den <= den_wire;
                end
                else if (prep_phase==2'd1)
                begin
                    f0_bc_q<=f0_bc;f0_ca_q<=f0_ca;prep_phase<=2'd2;
                end
                else if (prep_phase==2'd2)
                begin
                    prep_phase<=0;
                end
                else if (waiting)
                begin
                    done_seen <= done_seen | donewire;
                    // Cada divisor mantem q/r estaveis ate o proximo start.
                    if (&(done_seen | donewire))
                    begin
                        waiting <= 1'b0;
                        q0a <= qwire[0]; q0b <= qwire[1];
                        qxa <= qwire[2]; qxb <= qwire[3];
                        qya <= qwire[4]; qyb <= qwire[5];
                        r0a <= rwire[0]; r0b <= rwire[1];
                        rxa <= rwire[2]; rxb <= rwire[3];
                        rya <= rwire[4]; ryb <= rwire[5];
                        error <= |errwire;
                        ready <= !(|errwire);
                    end
                end
            end
        end
endmodule
