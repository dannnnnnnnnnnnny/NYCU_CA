//========================================================================
// Lab 1 - Booth Iterative Mul Unit
//========================================================================

`ifndef RISCV_INT_MUL_BOOTH_V
`define RISCV_INT_MUL_BOOTH_V

module imuldiv_IntMulBooth
(
  input         clk,
  input         reset,
  input  [31:0] mulreq_msg_a,
  input  [31:0] mulreq_msg_b,
  output [63:0] mulresp_msg_result,
  
  input         mulreq_val,
  output        mulreq_rdy,
  output        mulresp_val,
  input         mulresp_rdy
);
  
  wire a_mux_sel, a_reg_en, b_mux_sel, b_reg_en;
  wire counter_mux_sel, counter_reg_en;
  wire [2:0] op_mux_sel; 
  wire result_mux_sel, result_reg_en;
  wire [2:0] b_ltb;
  wire [3:0] counter_value;

  imuldiv_IntMulBoothDpath dpath
  (
    .clk                (clk),
    .reset              (reset),
    .mulreq_msg_a       (mulreq_msg_a),
    .mulreq_msg_b       (mulreq_msg_b),
    .mulresp_msg_result (mulresp_msg_result),
    
    .a_mux_sel          (a_mux_sel),
    .a_reg_en           (a_reg_en),
    .b_mux_sel          (b_mux_sel),
    .b_reg_en           (b_reg_en),
    .counter_mux_sel    (counter_mux_sel),
    .counter_reg_en     (counter_reg_en),
    .op_mux_sel         (op_mux_sel),
    .result_mux_sel     (result_mux_sel),
    .result_reg_en      (result_reg_en),

    .b_ltb              (b_ltb),
    .counter_value      (counter_value)
  );

  imuldiv_IntMulBoothCtrl ctrl
  (
    .clk                (clk),
    .reset              (reset),
    .mulreq_rdy         (mulreq_rdy),
    .mulreq_val         (mulreq_val),
    .mulresp_rdy        (mulresp_rdy),
    .mulresp_val        (mulresp_val),
    
    .a_mux_sel          (a_mux_sel),
    .a_reg_en           (a_reg_en),
    .b_mux_sel          (b_mux_sel),
    .b_reg_en           (b_reg_en),
    .counter_mux_sel    (counter_mux_sel),
    .counter_reg_en     (counter_reg_en),
    .op_mux_sel         (op_mux_sel),
    .result_mux_sel     (result_mux_sel),
    .result_reg_en      (result_reg_en),

    .b_ltb              (b_ltb),
    .counter_value      (counter_value)
  );

endmodule

//------------------------------------------------------------------------
// Datapath
//------------------------------------------------------------------------

module imuldiv_IntMulBoothDpath
(
  input         clk,
  input         reset,
  input  [31:0] mulreq_msg_a,       // Operand A
  input  [31:0] mulreq_msg_b,       // Operand B
  output [63:0] mulresp_msg_result, // Result of operation

  // from ctrl
  input         a_mux_sel,
  input         a_reg_en,
  input         b_mux_sel,
  input         b_reg_en,  
  input         counter_mux_sel,
  input         counter_reg_en,
  input   [2:0] op_mux_sel,
  input         result_mux_sel,
  input         result_reg_en,

  // to ctrl
  output  [2:0] b_ltb,          // B less three bits
  output  [3:0] counter_value
);

  //------------------------------------------------------------------------
  // A path
  //------------------------------------------------------------------------
  reg  [63:0] a_reg;
  wire [63:0] a_shift_out = a_reg << 2;   
  wire [63:0] a_mux_out   = (a_mux_sel) ? a_shift_out : {{32{mulreq_msg_a[31]}}, mulreq_msg_a[31:0]};

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      a_reg <= 64'b0;
    end else if (a_reg_en) begin
      a_reg <= a_mux_out;
    end
  end 


  //------------------------------------------------------------------------
  // B path
  //------------------------------------------------------------------------
  reg  [32:0] b_reg;
  wire [32:0] b_shift_out = b_reg >>> 2;
  wire [32:0] b_mux_out   = (b_mux_sel) ? b_shift_out : {mulreq_msg_b[31:0], 1'b0};

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      b_reg <= 33'b0;
    end else if (b_reg_en) begin
      b_reg <= b_mux_out;
    end
  end

  assign b_ltb = b_reg[2:0];  // B less three bits


  //------------------------------------------------------------------------
  // Counter path
  //------------------------------------------------------------------------
  reg  [3:0] counter_reg;
  wire [3:0] counter_mux_out = (counter_mux_sel) ? counter_reg - 4'd1 : 4'd15;

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      counter_reg <= 4'b0;
    end else if (counter_reg_en) begin
      counter_reg <= counter_mux_out;
    end
  end 

  assign counter_value = counter_reg;


  //------------------------------------------------------------------------
  // Operation path
  //------------------------------------------------------------------------
  reg  [63:0] result_reg;

  reg  [63:0] op_mux_out;
  always @(*) begin
    case (op_mux_sel)
      3'b000:  op_mux_out = 64'b0;                 // 0
      3'b001:  op_mux_out = a_reg;                 // +A
      3'b010:  op_mux_out = a_reg << 1;            // +2A
      3'b011:  op_mux_out = ~(a_reg << 1) + 64'b1; // -2A
      3'b100:  op_mux_out = ~a_reg + 64'b1;        // -A
      default: op_mux_out = 64'b0;                 // default 0
    endcase 
  end

  wire [63:0] result_mux_out = 
    (result_mux_sel) ? (result_reg + op_mux_out) : 64'b0;

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      result_reg <= 64'b0;
    end else if (result_reg_en) begin
      result_reg <= result_mux_out;
    end
  end


  //------------------------------------------------------------------------
  // Result path
  //------------------------------------------------------------------------
  assign mulresp_msg_result = result_reg;
  
  
endmodule

//------------------------------------------------------------------------
// Control Logic
//------------------------------------------------------------------------

module imuldiv_IntMulBoothCtrl
(
  input         clk,
  input         reset,
  input         mulreq_val,         // Request val Signal
  output        mulreq_rdy,         // Request rdy Signal
  output        mulresp_val,        // Response val Signal
  input         mulresp_rdy,        // Response rdy Signal

  // to dpath
  output        a_mux_sel,
  output        a_reg_en, 
  output        b_mux_sel,
  output        b_reg_en,
  output        counter_mux_sel,
  output        counter_reg_en,
  output  [2:0] op_mux_sel,
  output        result_mux_sel,
  output        result_reg_en,

  // from dpath
  input   [2:0] b_ltb,          // B less three bits
  input   [3:0] counter_value
);

  // FSM
  localparam ST_IDLE = 2'd0;
  localparam ST_CALC = 2'd1;
  localparam ST_DONE = 2'd2;
  reg [1:0]  state, state_n;     // current and next state

  // 狀態轉移，確保狀態在時脈上升緣或重置信號時才更新
  always @(posedge clk or posedge reset) begin
    if (reset) begin
      state   <= ST_IDLE;  // 狀態初始化
    end else begin
      state   <= state_n;  // 狀態轉移
    end
  end


  wire req_fire  = mulreq_val & mulreq_rdy;    // 輸入資料有效且可以資料資料
  wire resp_fire = mulresp_val & mulresp_rdy;  // 輸出資料有效且可以輸出資料

  reg a_mux_sel_r, a_reg_en_r, b_mux_sel_r, b_reg_en_r;
  reg counter_mux_sel_r, counter_reg_en_r;
  reg [2:0] op_mux_sel_r;
  reg result_mux_sel_r, result_reg_en_r;
  reg mulreq_rdy_r, mulresp_val_r;

  always @(*) begin
    // default values
    a_mux_sel_r       = 1'b0;
    a_reg_en_r        = 1'b0;
    b_mux_sel_r       = 1'b0;
    b_reg_en_r        = 1'b0;
    counter_mux_sel_r = 1'b0;
    counter_reg_en_r  = 1'b0;
    op_mux_sel_r      = 3'b000;
    result_mux_sel_r  = 1'b0;
    result_reg_en_r   = 1'b0;
    mulreq_rdy_r      = 1'b0;
    mulresp_val_r     = 1'b0;
    state_n           = state;   // hold state

    case (state)
      ST_IDLE: begin
        mulreq_rdy_r  = 1'b1;    // ready to accept request
        mulresp_val_r = 1'b0;    // not ready to send response
        state_n       = ST_IDLE; // default stay in IDLE

         // when request is accepted, move to CALC state
        if (req_fire) begin
          a_mux_sel_r       = 1'b0; // load A
          a_reg_en_r        = 1'b1;
          b_mux_sel_r       = 1'b0; // load B
          b_reg_en_r        = 1'b1;
          counter_mux_sel_r = 1'b0; // load counter with 15
          counter_reg_en_r  = 1'b1;
          result_mux_sel_r  = 1'b0; // clear result
          result_reg_en_r   = 1'b1;
          state_n           = ST_CALC;
        end
      end

      ST_CALC: begin
        a_mux_sel_r       = 1'b1; // shift A
        a_reg_en_r        = 1'b1;
        b_mux_sel_r       = 1'b1; // shift B
        b_reg_en_r        = 1'b1;
        counter_mux_sel_r = 1'b1; // counter - 1
        op_mux_sel_r      = 
          (b_ltb == 3'b001 || b_ltb == 3'b010)  ? 3'b001 :  // +A
          (b_ltb == 3'b011)                     ? 3'b010 :  // +2A
          (b_ltb == 3'b100)                     ? 3'b011 :  // -2A
          (b_ltb == 3'b101 || b_ltb == 3'b110)  ? 3'b100 :  // -A
                                                  3'b000 ;  // 0
        result_mux_sel_r  = 1'b1; // add/subtract to result
        result_reg_en_r   = 1'b1;
        
        // when counter is 0, move to DONE state
        if (counter_value > 4'd0) begin
          counter_reg_en_r= 1'b1;
          state_n         = ST_CALC; // default stay in CALC
        end else if (counter_value == 4'd0) begin
          counter_reg_en_r= 1'b0;
          state_n         = ST_DONE; // stay in CALC when counter not 0
        end
      end

      ST_DONE: begin
        mulreq_rdy_r      = 1'b0;    // not ready to accept request
        mulresp_val_r     = 1'b1;    // response is valid
        state_n           = ST_DONE; // default stay in DONE

        // when response is accepted, move to IDLE state
        if (resp_fire) begin
          state_n           = ST_IDLE;
        end
      end  

    endcase
  end 


  assign a_mux_sel       = a_mux_sel_r;
  assign a_reg_en        = a_reg_en_r;
  assign b_mux_sel       = b_mux_sel_r;
  assign b_reg_en        = b_reg_en_r;
  assign counter_mux_sel = counter_mux_sel_r;
  assign counter_reg_en  = counter_reg_en_r;
  assign op_mux_sel      = op_mux_sel_r;
  assign result_mux_sel  = result_mux_sel_r;
  assign result_reg_en   = result_reg_en_r;
  assign mulreq_rdy      = mulreq_rdy_r;
  assign mulresp_val     = mulresp_val_r;

endmodule

`endif
