//=========================================================================
// 7-Stage RISCV Scoreboard
//=========================================================================

`ifndef RISCV_CORE_SCOREBOARD_V
`define RISCV_CORE_SCOREBOARD_V

// Row primitive: tracks pending status, functional unit, and data age.
module riscv_CoreScoreboardRow (
  input        clk,
  input        reset,
  input        shift_en,
  input        new_wr,
  input  [2:0] new_fu,
  output reg   busy,
  output reg [2:0] fu,
  output reg [2:0] age
);

  localparam [2:0] FU_ALU = 3'd0;

  always @( posedge clk ) begin
    if ( reset ) begin
      busy <= 1'b0;
      fu   <= FU_ALU;
      age  <= 3'd0;
    end
    else begin
      if ( shift_en && busy && ( age != 3'd0 ) )
        age <= age - 3'd1;

      if ( busy && ( age == 3'd0 ) )
        busy <= 1'b0;

      if ( new_wr ) begin
        busy <= 1'b1;
        fu   <= new_fu;
        age  <= 3'd4;  // enter pipeline at X0
      end
    end
  end
endmodule

module riscv_CoreScoreboard (
  input            clk,
  input            reset,

  input            inst_val_Dhl,

  input      [4:0] src00,
  input            src00_en,
  input      [4:0] src01,
  input            src01_en,
  input      [4:0] src10,
  input            src10_en,
  input      [4:0] src11,
  input            src11_en,

  output           stall_0_hazard,
  output           stall_1_hazard,

  output     [3:0] src00_byp_mux_sel,
  output     [3:0] src01_byp_mux_sel,
  output     [3:0] src10_byp_mux_sel,
  output     [3:0] src11_byp_mux_sel,

  input      [4:0] dstA,
  input            dstA_en,
  input            stall_A_Dhl,
  input            is_muldiv_A,
  input            is_load_A,

  input            stall_X0hl,
  input            stall_X1hl
);

  // ----------------------------------------------------------------------
  // Encodings
  // ----------------------------------------------------------------------

  localparam [3:0] BYP_NONE = 4'd0;
  localparam [3:0] BYP_AX0  = 4'd1;
  localparam [3:0] BYP_AX1  = 4'd2;
  localparam [3:0] BYP_AX2  = 4'd3;
  localparam [3:0] BYP_AX3  = 4'd4;
  localparam [3:0] BYP_AW   = 4'd5;

  localparam [2:0] FU_ALU   = 3'd0;
  localparam [2:0] FU_LD    = 3'd1;
  localparam [2:0] FU_MD    = 3'd2;

  // ----------------------------------------------------------------------
  // State per architectural register (x1..x31)
  // ----------------------------------------------------------------------

  wire       busy_w [31:0];
  wire [2:0] fu_w   [31:0];
  wire [2:0] age_w  [31:0];

  wire shift_en = !stall_X0hl && !stall_X1hl;

  wire issue_A   = inst_val_Dhl && !stall_A_Dhl;
  wire new_write = issue_A && dstA_en && ( dstA != 5'd0 );
  wire [2:0] new_fu = is_load_A
                    ? FU_LD
                    : ( is_muldiv_A ? FU_MD : FU_ALU );

  genvar r;
  generate
    for ( r = 0; r < 32; r = r + 1 ) begin : ROW
      wire wr_this = new_write && ( dstA == r[4:0] ) && ( r != 0 );

      riscv_CoreScoreboardRow u_row (
        .clk     ( clk      ),
        .reset   ( reset    ),
        .shift_en( shift_en ),
        .new_wr  ( wr_this  ),
        .new_fu  ( new_fu   ),
        .busy    ( busy_w[r]),
        .fu      ( fu_w[r]  ),
        .age     ( age_w[r] )
      );

      if ( r == 0 ) begin : FORCE_X0
        wire _unused0 = &{ 1'b1 }; // keep hierarchy; x0 never pending
      end
    end
  endgenerate

  // ----------------------------------------------------------------------
  // Hazard predicates
  // ----------------------------------------------------------------------

  function automatic need_stall ( input [2:0] fu, input [2:0] age );
    begin
      case ( fu )
        FU_ALU : need_stall = 1'b0;              // ALU bypass from X0
        FU_LD  : need_stall = ( age == 3'd4 );   // load-use hazard
        FU_MD  : need_stall = ( age > 3'd1 );    // mul/div result ready after X2
        default: need_stall = 1'b0;
      endcase
    end
  endfunction

  function automatic [3:0] byp_of_age ( input [2:0] age );
    begin
      case ( age )
        3'd4   : byp_of_age = BYP_AX0;
        3'd3   : byp_of_age = BYP_AX1;
        3'd2   : byp_of_age = BYP_AX2;
        3'd1   : byp_of_age = BYP_AX3;
        3'd0   : byp_of_age = BYP_AW;
        default: byp_of_age = BYP_NONE;
      endcase
    end
  endfunction

  // ----------------------------------------------------------------------
  // Compare every row against each source
  // ----------------------------------------------------------------------

  wire        h0_src00_vec [31:0];
  wire        h0_src01_vec [31:0];
  wire        h1_src10_vec [31:0];
  wire        h1_src11_vec [31:0];

  wire [3:0]  byp00_vec    [31:0];
  wire [3:0]  byp01_vec    [31:0];
  wire [3:0]  byp10_vec    [31:0];
  wire [3:0]  byp11_vec    [31:0];

  generate
    for ( r = 0; r < 32; r = r + 1 ) begin : HAZ_BYP
      assign h0_src00_vec[r] = src00_en && ( src00 == r[4:0] ) && busy_w[r]
                             && need_stall( fu_w[r], age_w[r] );
      assign h0_src01_vec[r] = src01_en && ( src01 == r[4:0] ) && busy_w[r]
                             && need_stall( fu_w[r], age_w[r] );

      assign h1_src10_vec[r] = src10_en && ( src10 == r[4:0] ) && busy_w[r]
                             && need_stall( fu_w[r], age_w[r] );
      assign h1_src11_vec[r] = src11_en && ( src11 == r[4:0] ) && busy_w[r]
                             && need_stall( fu_w[r], age_w[r] );

      assign byp00_vec[r] = ( src00_en && ( src00 == r[4:0] ) && busy_w[r] )
                          ? byp_of_age( age_w[r] ) : BYP_NONE;
      assign byp01_vec[r] = ( src01_en && ( src01 == r[4:0] ) && busy_w[r] )
                          ? byp_of_age( age_w[r] ) : BYP_NONE;
      assign byp10_vec[r] = ( src10_en && ( src10 == r[4:0] ) && busy_w[r] )
                          ? byp_of_age( age_w[r] ) : BYP_NONE;
      assign byp11_vec[r] = ( src11_en && ( src11 == r[4:0] ) && busy_w[r] )
                          ? byp_of_age( age_w[r] ) : BYP_NONE;
    end
  endgenerate

  // ----------------------------------------------------------------------
  // Reduce results
  // ----------------------------------------------------------------------

  integer k;

  reg       h0_src00_any;
  reg       h0_src01_any;
  reg       h1_src10_any;
  reg       h1_src11_any;

  reg [3:0] byp00_or;
  reg [3:0] byp01_or;
  reg [3:0] byp10_or;
  reg [3:0] byp11_or;

  always @(*) begin
    h0_src00_any = 1'b0;
    h0_src01_any = 1'b0;
    h1_src10_any = 1'b0;
    h1_src11_any = 1'b0;

    byp00_or = BYP_NONE;
    byp01_or = BYP_NONE;
    byp10_or = BYP_NONE;
    byp11_or = BYP_NONE;

    for ( k = 0; k < 32; k = k + 1 ) begin
      h0_src00_any = h0_src00_any | h0_src00_vec[k];
      h0_src01_any = h0_src01_any | h0_src01_vec[k];
      h1_src10_any = h1_src10_any | h1_src10_vec[k];
      h1_src11_any = h1_src11_any | h1_src11_vec[k];

      byp00_or = byp00_or | byp00_vec[k];
      byp01_or = byp01_or | byp01_vec[k];
      byp10_or = byp10_or | byp10_vec[k];
      byp11_or = byp11_or | byp11_vec[k];
    end
  end

  wire issue_A_ok  = issue_A && !stall_0_hazard;
  wire new_write_A = issue_A_ok && dstA_en && ( dstA != 5'd0 );
  wire h1_pair     = new_write_A
                   && ( ( src10_en && ( src10 == dstA ) )
                     || ( src11_en && ( src11 == dstA ) ) );

  assign stall_0_hazard = h0_src00_any | h0_src01_any;
  assign stall_1_hazard = h1_src10_any | h1_src11_any | h1_pair | stall_0_hazard;

  assign src00_byp_mux_sel = byp00_or;
  assign src01_byp_mux_sel = byp01_or;
  assign src10_byp_mux_sel = byp10_or;
  assign src11_byp_mux_sel = byp11_or;

endmodule

`endif
