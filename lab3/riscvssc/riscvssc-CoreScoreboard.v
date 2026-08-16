//=========================================================================
// 7-Stage RISCV Scoreboard (Dual Issue)
//=========================================================================

`ifndef RISCV_CORE_SCOREBOARD_V
`define RISCV_CORE_SCOREBOARD_V

module riscv_CoreScoreboard
(
  input            clk,
  input            reset,

  // Slot A (pipeline A) decode information
  input            inst_val_Dhl,

  input      [4:0] src00,
  input            src00_en,
  input      [4:0] src01,
  input            src01_en,

  // Slot B (pipeline B) decode information
  input            inst_val_B_Dhl,

  input      [4:0] src10,
  input            src10_en,
  input      [4:0] src11,
  input            src11_en,

  // Hazard feedback
  output           stall_0_hazard,
  output           stall_1_hazard,

  // Bypass selections for slot A sources (match CoreCtrl encodings)
  output     [3:0] src00_byp_mux_sel,
  output     [3:0] src01_byp_mux_sel,
  // Bypass selections for slot B sources
  output     [3:0] src10_byp_mux_sel,
  output     [3:0] src11_byp_mux_sel,

  // Destination bookkeeping for each pipeline
  input      [4:0] dstA,
  input            dstA_en,
  input            stall_A_Dhl,
  input            is_muldiv_A,
  input            is_load_A,

  input      [4:0] dstB,
  input            dstB_en,
  input            stall_B_Dhl,
  input            is_muldiv_B,
  input            is_load_B,

  // Pipeline advance information (shared between both pipelines)
  input            stall_X0hl,
  input            stall_X1hl
);

  // ----------------------------------------------------------------------
  // Bypass encoding (matches riscvssc-CoreCtrl.v constants)
  // ----------------------------------------------------------------------

  localparam [3:0] BYP_NONE   = 4'd0;
  localparam [3:0] BYP_AX0    = 4'd1;
  localparam [3:0] BYP_AX1    = 4'd2;
  localparam [3:0] BYP_AX2    = 4'd3;
  localparam [3:0] BYP_AX3    = 4'd4;
  localparam [3:0] BYP_AW     = 4'd5;
  localparam [3:0] BYP_BX0    = 4'd6;
  localparam [3:0] BYP_BX1    = 4'd7;
  localparam [3:0] BYP_BX2    = 4'd8;
  localparam [3:0] BYP_BX3    = 4'd9;
  localparam [3:0] BYP_BW     = 4'd10;

  // For slot B (opB) bypass mux encodings
  localparam [3:0] BYP_AX0_B  = 4'd1;
  localparam [3:0] BYP_AX1_B  = 4'd2;
  localparam [3:0] BYP_AX2_B  = 4'd3;
  localparam [3:0] BYP_AX3_B  = 4'd4;
  localparam [3:0] BYP_AW_B   = 4'd5;
  localparam [3:0] BYP_BX0_B  = 4'd6;
  localparam [3:0] BYP_BX1_B  = 4'd7;
  localparam [3:0] BYP_BX2_B  = 4'd8;
  localparam [3:0] BYP_BX3_B  = 4'd9;
  localparam [3:0] BYP_BW_B   = 4'd10;

  // ----------------------------------------------------------------------
  // Functional-unit tags
  // ----------------------------------------------------------------------

  localparam [2:0] FU_A_ALU = 3'd0;
  localparam [2:0] FU_A_LD  = 3'd1;
  localparam [2:0] FU_A_MD  = 3'd2;
  localparam [2:0] FU_B_ALU = 3'd3;
  localparam [2:0] FU_B_LD  = 3'd4;
  localparam [2:0] FU_B_MD  = 3'd5;

  // ----------------------------------------------------------------------
  // Scoreboard tables
  // ----------------------------------------------------------------------

  reg        busy_table [0:31];
  reg [2:0]  fu_table   [0:31];
  reg [2:0]  age_table  [0:31];   // 4 -> X0 ... 0 -> W

  integer i;

  // ----------------------------------------------------------------------
  // Helpers
  // ----------------------------------------------------------------------

  function automatic is_fu_A ( input [2:0] fu );
    is_fu_A = ( fu == FU_A_ALU ) || ( fu == FU_A_LD ) || ( fu == FU_A_MD );
  endfunction

  function automatic is_fu_B ( input [2:0] fu );
    is_fu_B = ( fu == FU_B_ALU ) || ( fu == FU_B_LD ) || ( fu == FU_B_MD );
  endfunction

  function automatic need_stall ( input [2:0] fu, input [2:0] age );
    begin
      case ( fu )
        FU_A_ALU : need_stall = 1'b0;
        FU_A_LD  : need_stall = ( age == 3'd4 );      // load-use while in X0
        FU_A_MD  : need_stall = ( age > 3'd1 );       // mul/div ready after X2
        FU_B_ALU : need_stall = 1'b0;
        FU_B_LD  : need_stall = ( age == 3'd4 );
        FU_B_MD  : need_stall = ( age > 3'd1 );
        default  : need_stall = 1'b0;
      endcase
    end
  endfunction

  function automatic [3:0] byp_code_srcA ( input [2:0] fu, input [2:0] age );
    begin
      case ( fu )
        FU_A_ALU, FU_A_LD, FU_A_MD :
          case ( age )
            3'd4   : byp_code_srcA = BYP_AX0;
            3'd3   : byp_code_srcA = BYP_AX1;
            3'd2   : byp_code_srcA = BYP_AX2;
            3'd1   : byp_code_srcA = BYP_AX3;
            3'd0   : byp_code_srcA = BYP_AW;
            default: byp_code_srcA = BYP_NONE;
          endcase

        FU_B_ALU, FU_B_LD, FU_B_MD :
          case ( age )
            3'd4   : byp_code_srcA = BYP_BX0;
            3'd3   : byp_code_srcA = BYP_BX1;
            3'd2   : byp_code_srcA = BYP_BX2;
            3'd1   : byp_code_srcA = BYP_BX3;
            3'd0   : byp_code_srcA = BYP_BW;
            default: byp_code_srcA = BYP_NONE;
          endcase

        default: byp_code_srcA = BYP_NONE;
      endcase
    end
  endfunction

  function automatic [3:0] byp_code_srcB ( input [2:0] fu, input [2:0] age );
    begin
      case ( fu )
        FU_A_ALU, FU_A_LD, FU_A_MD :
          case ( age )
            3'd4   : byp_code_srcB = BYP_AX0_B;
            3'd3   : byp_code_srcB = BYP_AX1_B;
            3'd2   : byp_code_srcB = BYP_AX2_B;
            3'd1   : byp_code_srcB = BYP_AX3_B;
            3'd0   : byp_code_srcB = BYP_AW_B;
            default: byp_code_srcB = BYP_NONE;
          endcase

        FU_B_ALU, FU_B_LD, FU_B_MD :
          case ( age )
            3'd4   : byp_code_srcB = BYP_BX0_B;
            3'd3   : byp_code_srcB = BYP_BX1_B;
            3'd2   : byp_code_srcB = BYP_BX2_B;
            3'd1   : byp_code_srcB = BYP_BX3_B;
            3'd0   : byp_code_srcB = BYP_BW_B;
            default: byp_code_srcB = BYP_NONE;
          endcase

        default: byp_code_srcB = BYP_NONE;
      endcase
    end
  endfunction

  // ----------------------------------------------------------------------
  // Slot-level hazard detection and bypass selection
  // ----------------------------------------------------------------------

  // Guarded array lookups
  wire       busy_src00 = src00_en && ( src00 != 5'd0 ) && busy_table[src00];
  wire [2:0] fu_src00   = fu_table[src00];
  wire [2:0] age_src00  = age_table[src00];

  wire       busy_src01 = src01_en && ( src01 != 5'd0 ) && busy_table[src01];
  wire [2:0] fu_src01   = fu_table[src01];
  wire [2:0] age_src01  = age_table[src01];

  wire       busy_src10 = src10_en && ( src10 != 5'd0 ) && busy_table[src10];
  wire [2:0] fu_src10   = fu_table[src10];
  wire [2:0] age_src10  = age_table[src10];

  wire       busy_src11 = src11_en && ( src11 != 5'd0 ) && busy_table[src11];
  wire [2:0] fu_src11   = fu_table[src11];
  wire [2:0] age_src11  = age_table[src11];

  wire stallA_pipe = ( busy_src00 && need_stall( fu_src00, age_src00 ) )
                  || ( busy_src01 && need_stall( fu_src01, age_src01 ) );
  assign stall_0_hazard = stall_A_Dhl || stallA_pipe;

  wire stallB_pipe = ( busy_src10 && need_stall( fu_src10, age_src10 ) )
                  || ( busy_src11 && need_stall( fu_src11, age_src11 ) );

  wire new_write_A;
  wire new_write_B;

  wire issue_A_candidate = inst_val_Dhl && !stall_A_Dhl;
  assign new_write_A = issue_A_candidate && !stall_0_hazard
                     && dstA_en && ( dstA != 5'd0 );

  wire hazard_pair = new_write_A
                  && ( ( src10_en && ( src10 == dstA ) )
                    || ( src11_en && ( src11 == dstA ) ) );

  assign stall_1_hazard = stall_B_Dhl || stall_0_hazard || stallB_pipe || hazard_pair;

  wire issue_B_candidate = inst_val_B_Dhl && !stall_B_Dhl;
  assign new_write_B = issue_B_candidate && !stall_1_hazard
                     && dstB_en && ( dstB != 5'd0 );

  assign src00_byp_mux_sel = ( busy_src00 )
                           ? byp_code_srcA( fu_src00, age_src00 )
                           : BYP_NONE;
  assign src01_byp_mux_sel = ( busy_src01 )
                           ? byp_code_srcA( fu_src01, age_src01 )
                           : BYP_NONE;
  assign src10_byp_mux_sel = ( busy_src10 )
                           ? byp_code_srcB( fu_src10, age_src10 )
                           : BYP_NONE;
  assign src11_byp_mux_sel = ( busy_src11 )
                           ? byp_code_srcB( fu_src11, age_src11 )
                           : BYP_NONE;

  // ----------------------------------------------------------------------
  // Scoreboard state update
  // ----------------------------------------------------------------------

  wire [2:0] new_fu_A = is_muldiv_A ? FU_A_MD
                       : is_load_A  ? FU_A_LD
                                    : FU_A_ALU;
  wire [2:0] new_fu_B = is_muldiv_B ? FU_B_MD
                       : is_load_B  ? FU_B_LD
                                    : FU_B_ALU;

  wire shift_A = !stall_X0hl && !stall_X1hl;
  wire shift_B = shift_A;

  always @( posedge clk ) begin
    if ( reset ) begin
      for ( i = 0; i < 32; i = i + 1 ) begin
        busy_table[i] <= 1'b0;
        fu_table[i]   <= FU_A_ALU;
        age_table[i]  <= 3'd0;
      end
    end
    else begin
      for ( i = 0; i < 32; i = i + 1 ) begin
        if ( busy_table[i] ) begin
          if ( is_fu_A( fu_table[i] ) ) begin
            if ( shift_A && ( age_table[i] != 3'd0 ) )
              age_table[i] <= age_table[i] - 3'd1;
          end
          else begin
            if ( shift_B && ( age_table[i] != 3'd0 ) )
              age_table[i] <= age_table[i] - 3'd1;
          end

          if ( age_table[i] == 3'd0 )
            busy_table[i] <= 1'b0;
        end
      end

      if ( new_write_B ) begin
        busy_table[dstB] <= 1'b1;
        fu_table[dstB]   <= new_fu_B;
        age_table[dstB]  <= 3'd4;
      end

      if ( new_write_A ) begin
        busy_table[dstA] <= 1'b1;
        fu_table[dstA]   <= new_fu_A;
        age_table[dstA]  <= 3'd4;
      end
    end
  end

endmodule

`endif
