`timescale 1ns/1ps
// Testa o modulo real ligado ao shader: direcoes e fallback de luz.
module Model_Light_Direction_TB;
    reg [4:0] model_id;
    reg signed [31:0] dx,dy,dz;
    wire signed [31:0] ox,oy,oz;
    integer j;
    Model_Light_Direction dut
    (
        .model_id(model_id),.default_x(dx),.default_y(dy),.default_z(dz),
        .out_x(ox),.out_y(oy),.out_z(oz)
    );
    task check;
        input [4:0] id;
        input signed [31:0] x,y,z;
        begin
            model_id=id;#2;
            if (ox!==x || oy!==y || oz!==z)
                $fatal(1,"V532 light mismatch model=%0d x=%0d y=%0d z=%0d",model_id,ox,oy,oz);
        end
    endtask
    initial
    begin
        dx=32'sd26755;dy=32'sd39322;dz=-32'sd45056;
        check(5'd10,32'sd0,32'sd38011,-32'sd53387);
        check(5'd11,32'sd9830,32'sd39281,-32'sd51530);
        check(5'd12,32'sd0,32'sd65536,32'sd0);
        check(5'd13,32'sd3277,32'sd38011,-32'sd53286);
        check(5'd14,32'sd13107,32'sd48169,-32'sd42461);
        check(5'd15,32'sd3277,32'sd38011,-32'sd53286);
        check(5'd19,32'sd24576,32'sd49152,-32'sd32768);
        check(5'd20,32'sd24576,32'sd49152,-32'sd32768);
        for(j=0;j<21;j=j+1)
        begin
            if(j!=10 && j!=11 && j!=12 && j!=13 && j!=14 && j!=15 && j!=19 && j!=20)
                check(j[4:0],dx,dy,dz);
        end
        for(j=21;j<=23;j=j+1) check(j[4:0],-32'sd21639,32'sd44589,-32'sd42622);
        check(5'd24,dx,dy,dz);check(5'd25,dx,dy,dz);
        $display("PASS_LIGHT_DIRECTIONS 5_geometry_optimized legacy_preserved fallback=OK");
        $stop;
    end
endmodule
