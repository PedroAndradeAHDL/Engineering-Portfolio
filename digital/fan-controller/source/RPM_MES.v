module RPM_MES(
	
	input REV,
	input RST,
	input LLC,
	input FR,
	input [4:0]CORE_FREQ,
	
	output reg [11:0]NUM_REV_S,
	output reg [11:0]VEL


	);

	reg AX;
	reg AX2;
	reg [11:0]TMP;
	reg WRNG;

	
	reg [10:0]A; //ajuste de sensibilidade
	
	always@(*)
		begin
			if(!RST)
				begin
					A = 11'b0;
				end
			else
				begin
					A = 25 * CORE_FREQ;
				end
		end



	//sistema de determinaçao de RPM/s
	always@(posedge REV or negedge RST or posedge AX)
		begin
			if(!RST)
				begin
					NUM_REV_S = 12'b0;
					AX2 = 1'b0;
				end
			else
				begin
					if(AX)
						begin
							NUM_REV_S = 1'b0;
							AX2 = 1'b1;
						end
					else
						begin
							NUM_REV_S = NUM_REV_S + 1'b1;
							AX2 = 1'b0;
						end
				end

		end
		
		
		always@(posedge LLC or negedge RST or posedge AX2)
			begin
				if(!RST)
					begin
						VEL = 12'b0;
					end
				else
					begin
						if(AX2)
							begin
								AX = 1'b0;
							end
						else
							begin
								if(WRNG)
									begin
										VEL = 1'b0;
										AX = 1'b1;
									end
								else
									begin
										VEL = NUM_REV_S * 60;
										AX = 1'b1;
									end
							end
					end
			end
			
		
		always@(posedge FR or negedge RST)
			begin
				if(!RST)
					begin
						TMP = 1'b0;
						WRNG = 1'b0;
					end
				else
					begin
						if(!REV)
							begin
								if(TMP != A)
									begin
										TMP = TMP + 1'b1;
									end
								else
									begin
										TMP = A;
										WRNG = 1'b1;
									end
							end
						else
							begin
								TMP = 1'b0;
								WRNG = 1'b0;
							end
					end
			end
			
			
			
			
			
	
			
endmodule 





