//========================================================================
// Lab 1 - Iterative Div Unit
//========================================================================

`ifndef RISCV_INT_DIV_ITERATIVE_V
`define RISCV_INT_DIV_ITERATIVE_V

`include "imuldiv-DivReqMsg.v"

module imuldiv_IntDivIterative
(

  input         clk,
  input         reset,

  input         divreq_msg_fn,
  input  [31:0] divreq_msg_a,
  input  [31:0] divreq_msg_b,
  output [63:0] divresp_msg_result,

  input         divreq_val,
  output        divreq_rdy,
  output        divresp_val,
  input         divresp_rdy
);

  // ---- Ctrl <-> Dpath ----
  wire         b_reg_en;
  wire         a_mux_sel, a_reg_en, sub_mux_sel;
  wire         counter_mux_sel, counter_reg_en;
  wire         fn_reg_en, rem_sign_reg_en, quo_sign_reg_en;
  wire         rem_sign_mux_sel, quo_sign_mux_sel;

  wire         fn, sub_sign, quo_sign, rem_sign;
  wire [4:0]   counter_value;


  imuldiv_IntDivIterativeDpath dpath
  (
    .clk                (clk),
    .reset              (reset),
    
    .divreq_msg_fn      (divreq_msg_fn),
    .divreq_msg_a       (divreq_msg_a),
    .divreq_msg_b       (divreq_msg_b),
    .divresp_msg_result (divresp_msg_result),

    // from control module
    .b_reg_en           (b_reg_en),
    .a_mux_sel          (a_mux_sel),
    .a_reg_en           (a_reg_en),
    .sub_mux_sel        (sub_mux_sel),
    .counter_mux_sel    (counter_mux_sel),
    .counter_reg_en     (counter_reg_en),
    .fn_reg_en          (fn_reg_en),
    .rem_sign_reg_en    (rem_sign_reg_en),
    .quo_sign_reg_en    (quo_sign_reg_en),
    .rem_sign_mux_sel   (rem_sign_mux_sel),
    .quo_sign_mux_sel   (quo_sign_mux_sel),

    // to control module
    .fn                 (fn),
    .sub_sign           (sub_sign),
    .counter_value      (counter_value),
    .quo_sign           (quo_sign),
    .rem_sign           (rem_sign)
  );

  imuldiv_IntDivIterativeCtrl ctrl
  (
    .clk                (clk),
    .reset              (reset),

    .divreq_val         (divreq_val),
    .divreq_rdy         (divreq_rdy),
    .divresp_val        (divresp_val),
    .divresp_rdy        (divresp_rdy),

    // to datapath
    .b_reg_en           (b_reg_en),
    .a_mux_sel          (a_mux_sel),
    .a_reg_en           (a_reg_en),
    .sub_mux_sel        (sub_mux_sel),
    .counter_mux_sel    (counter_mux_sel),
    .counter_reg_en     (counter_reg_en),
    .fn_reg_en          (fn_reg_en),
    .rem_sign_reg_en    (rem_sign_reg_en),
    .quo_sign_reg_en    (quo_sign_reg_en),
    .rem_sign_mux_sel   (rem_sign_mux_sel),
    .quo_sign_mux_sel   (quo_sign_mux_sel),

    // from datapath
    .fn                 (fn),
    .sub_sign           (sub_sign),
    .counter_value      (counter_value),
    .quo_sign           (quo_sign),
    .rem_sign           (rem_sign)
  );

endmodule


//------------------------------------------------------------------------
// Datapath
//------------------------------------------------------------------------
module imuldiv_IntDivIterativeDpath
(
  input         clk,
  input         reset,

  input         divreq_msg_fn,      // Function of MulDiv Unit
  input  [31:0] divreq_msg_a,       // Operand A
  input  [31:0] divreq_msg_b,       // Operand B
  output [63:0] divresp_msg_result, // Result of operation

  // from control module
  input         b_reg_en,
  input         a_mux_sel,
  input         a_reg_en,
  input         sub_mux_sel,
  input         counter_mux_sel,
  input         counter_reg_en,
  input         fn_reg_en,
  input         rem_sign_reg_en, 
  input         quo_sign_reg_en, 
  input         rem_sign_mux_sel,
  input         quo_sign_mux_sel,

  // to control module  
  output        fn,
  output        sub_sign,
  output [4:0]  counter_value,
  output        quo_sign,
  output        rem_sign
);


  //----------------------------------------------------------------------
  // sign path
  //----------------------------------------------------------------------

  // fn : 除法運算種類 (signed or unsigned)
  reg fn_reg;   
  always @( posedge clk or posedge reset) begin
    if ( reset ) begin
      fn_reg <= 1'b0;
    end
    else if ( fn_reg_en ) begin
      fn_reg <= divreq_msg_fn;
    end
  end   
  assign fn = fn_reg;   // 將除法運算種類傳給控制單元

  // quo_sign : 商數的正負值
  wire a_sign = divreq_msg_a[31];
  wire b_sign = divreq_msg_b[31];
  reg  quo_sign_reg;
  always @( posedge clk or posedge reset) begin
    if ( reset ) begin
      quo_sign_reg <= 1'b0;
    end
    else if ( quo_sign_reg_en ) begin
      quo_sign_reg <= a_sign ^ b_sign;    // 商數的正負值
    end
  end   
  assign quo_sign = quo_sign_reg;  // 將商數的正負值傳給控制單元

  // rem_sign : 餘數的正負值
  reg  rem_sign_reg;
  always @( posedge clk or posedge reset) begin
    if ( reset ) begin
      rem_sign_reg <= 1'b0;
    end
    else if ( rem_sign_reg_en ) begin
      rem_sign_reg <= a_sign;    // 餘數的正負值
    end
  end   
  assign rem_sign = rem_sign_reg;  // 將餘數的正負值傳給控制單元


  //----------------------------------------------------------------------
  // b path
  //----------------------------------------------------------------------
  reg  [64:0] b_reg;

  wire [31:0] unsigned_b 
    = ((divreq_msg_fn == `IMULDIV_DIVREQ_MSG_FUNC_SIGNED  ) && b_sign) ? ~divreq_msg_b + 1'b1
    : ( divreq_msg_fn == `IMULDIV_DIVREQ_MSG_FUNC_SIGNED  )            ?  divreq_msg_b 
    : ( divreq_msg_fn == `IMULDIV_DIVREQ_MSG_FUNC_UNSIGNED)            ?  divreq_msg_b
    :                                                              32'bx;      

  always @( posedge clk or posedge reset) begin 
    if ( reset ) begin
      b_reg <= 65'b0;
    end
    else if ( b_reg_en ) begin
      b_reg <= {1'b0, unsigned_b, 32'b0};   // b_reg 左移 32 bit 後載入
    end
  end


  //----------------------------------------------------------------------
  // a path
  //----------------------------------------------------------------------
  reg  [64:0] a_reg;
  wire [31:0] unsigned_a 
  = ((divreq_msg_fn == `IMULDIV_DIVREQ_MSG_FUNC_SIGNED  ) && a_sign) ? ~divreq_msg_a + 1'b1
  : ( divreq_msg_fn == `IMULDIV_DIVREQ_MSG_FUNC_SIGNED  )            ?  divreq_msg_a 
  : ( divreq_msg_fn == `IMULDIV_DIVREQ_MSG_FUNC_UNSIGNED)            ?  divreq_msg_a
  :                                                              32'bx; 

  wire [64:0] a_shift_out = {a_reg[63:0], 1'b0}; // a_reg 左移 1 bit
  wire [64:0] sub_out     = a_shift_out - b_reg;
  wire [64:0] sub_mux_out = ( sub_mux_sel ) ? a_shift_out : {sub_out[64:1], 1'b1};
  wire [64:0] a_mux_out   = ( a_mux_sel   ) ? sub_mux_out : {33'b0, unsigned_a};

  always @( posedge clk or posedge reset) begin
    if ( reset ) begin
      a_reg <= 65'b0;
    end
    else if ( a_reg_en ) begin
      a_reg <= a_mux_out;
    end
  end

  assign sub_sign = sub_out[64];  // 將 a-b 的結果的 sign bit 傳給控制單元


  //----------------------------------------------------------------------
  // counter path
  //----------------------------------------------------------------------
  reg  [4:0] counter_reg;
  wire [4:0] counter_mux_out 
    = ( counter_mux_sel ) ? ( counter_reg - 5'd1 ) : 5'd31; // 選擇要不要初始化成 31
  
  always @( posedge clk or posedge reset) begin
    if ( reset ) begin
      counter_reg <= 5'b0;
    end
    else if ( counter_reg_en ) begin  
      counter_reg <= counter_mux_out;
    end
  end

  assign counter_value = counter_reg;  // 將 counter 的值傳給控制單元


  //----------------------------------------------------------------------
  // output path
  //----------------------------------------------------------------------
  wire [31:0] signed_remainder = ( rem_sign_mux_sel ) ? ~a_reg[63:32] + 32'd1 : a_reg[63:32]; 
  wire [31:0] signed_quotient  = ( quo_sign_mux_sel ) ? ~a_reg[31:0] + 32'd1 : a_reg[31:0];
  assign      divresp_msg_result = {signed_remainder, signed_quotient};

endmodule

//------------------------------------------------------------------------
// Control Logic
//------------------------------------------------------------------------
module imuldiv_IntDivIterativeCtrl
(
  input         clk,
  input         reset,

  input         divreq_val,
  output        divreq_rdy,
  output        divresp_val,
  input         divresp_rdy,

  // to datapath
  output        b_reg_en,

  output        a_mux_sel,
  output        a_reg_en,
  output        sub_mux_sel,

  output        counter_mux_sel,
  output        counter_reg_en,

  output        fn_reg_en,
  output        rem_sign_reg_en,  
  output        quo_sign_reg_en,

  output        rem_sign_mux_sel,
  output        quo_sign_mux_sel,

  // from datapath
  input         fn,
  input         sub_sign,
  input  [4:0]  counter_value,
  input         quo_sign,
  input         rem_sign
);
  
  // FSM
  localparam ST_IDLE = 2'd0;
  localparam ST_CALC = 2'd1;
  localparam ST_DONE = 2'd2;
  reg [1:0]  state, state_n;     // current and next state

  // 循序邏輯：狀態轉移時可以確保狀態在時脈上升緣或重置信號時才更新
  always @(posedge clk or posedge reset) begin
    if (reset) begin
      state   <= ST_IDLE;  // 狀態初始化
    end else begin
      state   <= state_n;  // 狀態轉移
    end
  end


  wire req_fire  = divreq_val & divreq_rdy;    // 輸入資料有效且可以資料資料
  wire resp_fire = divresp_val & divresp_rdy;  // 輸出資料有效且可以輸出資料
  

  reg b_reg_en_r;
  reg a_mux_sel_r, a_reg_en_r, sub_mux_sel_r;
  reg counter_mux_sel_r, counter_reg_en_r;
  reg fn_reg_en_r, rem_sign_reg_en_r, quo_sign_reg_en_r;
  reg rem_sign_mux_sel_r, quo_sign_mux_sel_r;

  reg divreq_rdy_r, divresp_val_r;

  // 組合邏輯：決定下一個狀態和輸出信號
  always @(*) begin
    
    // default values
    b_reg_en_r         = 1'b0;
    a_mux_sel_r        = 1'b0;
    a_reg_en_r         = 1'b0;
    sub_mux_sel_r      = 1'b0;
    counter_mux_sel_r  = 1'b0;
    counter_reg_en_r   = 1'b0;
    fn_reg_en_r        = 1'b0;
    rem_sign_reg_en_r  = 1'b0;
    quo_sign_reg_en_r  = 1'b0;
    rem_sign_mux_sel_r = 1'b0;
    quo_sign_mux_sel_r = 1'b0;
    divreq_rdy_r       = 1'b0;
    divresp_val_r      = 1'b0;
    state_n            = state; // stay in current state
    
    case ( state )
      ST_IDLE: begin
        // IDLE State
        divreq_rdy_r       = 1'b1;    // 可以接收輸入資料
        divresp_val_r      = 1'b0;    // 輸出的資料無效
        state_n            = ST_IDLE; // 預設保持在 IDLE 狀態

        // transition to CALC state
        if ( req_fire ) begin
          b_reg_en_r         = 1'b1;    // 載入除數
          a_mux_sel_r        = 1'b0;    // 選擇載入被除數
          a_reg_en_r         = 1'b1;    // 載入被除數
          counter_mux_sel_r  = 1'b0;    // 初始化 counter 為 31
          counter_reg_en_r   = 1'b1;    // 載入 counter
          fn_reg_en_r        = 1'b1;    // 載入運算種類
          rem_sign_reg_en_r  = 1'b1;    // 載入餘數正負值
          quo_sign_reg_en_r  = 1'b1;    // 載入商數正負值

          state_n            = ST_CALC; // 狀態轉移到 CALC 狀態
        end 
      end

      ST_CALC: begin
          b_reg_en_r         = 1'b0;      // 除數不變
          a_mux_sel_r        = 1'b1;      // 預設左移
          a_reg_en_r         = 1'b1;      // 左移後載入
          sub_mux_sel_r      = sub_sign;  // 是否做減法取決於 sub_sign
          counter_mux_sel_r  = 1'b1;      // 預設減 1
          fn_reg_en_r        = 1'b0;      // 運算種類不變
          rem_sign_reg_en_r  = 1'b0;      // 餘數正負值不變
          quo_sign_reg_en_r  = 1'b0;      // 商數正負值不變

          divreq_rdy_r       = 1'b0;    // 計算時不接收輸入資料
          divresp_val_r      = 1'b0;    // 輸出的資料無效
          
        // CALC State
        if (counter_value != 5'd0) begin
          counter_reg_en_r   = 1'b1;    // counter 不為 0 時才繼續減 1
          state_n            = ST_CALC; // 預設保持在 CALC 狀態
        // transition to DONE state 
        end else if ( counter_value == 5'd0 ) begin
          counter_reg_en_r   = 1'b0;    // counter 為 0 時不再減 1
          state_n            = ST_DONE; // 狀態轉移到 DONE 狀態
        end
      end

      ST_DONE: begin
        rem_sign_mux_sel_r = (fn == `IMULDIV_DIVREQ_MSG_FUNC_SIGNED && rem_sign) ? 1'b1 : 1'b0;  
        quo_sign_mux_sel_r = (fn == `IMULDIV_DIVREQ_MSG_FUNC_SIGNED && quo_sign) ? 1'b1 : 1'b0;  
        divreq_rdy_r       = 1'b0;    // 不接收輸入資料
        divresp_val_r      = 1'b1;    // 輸出的資料有效

        // DONE State
        if ( !resp_fire ) begin
          state_n            = ST_DONE; // 預設保持在 DONE 狀態
        // transition to IDLE state
        end else begin
          state_n            = ST_IDLE; // 狀態轉移到 IDLE 狀態
        end
      end
    endcase
  end

  // output signals
  assign b_reg_en          = b_reg_en_r;   
  assign a_mux_sel         = a_mux_sel_r;
  assign a_reg_en          = a_reg_en_r;
  assign sub_mux_sel       = sub_mux_sel_r;
  assign counter_mux_sel   = counter_mux_sel_r;
  assign counter_reg_en    = counter_reg_en_r;
  assign fn_reg_en         = fn_reg_en_r;
  assign rem_sign_reg_en   = rem_sign_reg_en_r;
  assign quo_sign_reg_en   = quo_sign_reg_en_r;
  assign rem_sign_mux_sel  = rem_sign_mux_sel_r;
  assign quo_sign_mux_sel  = quo_sign_mux_sel_r;

  assign divreq_rdy        = divreq_rdy_r;
  assign divresp_val       = divresp_val_r;

endmodule

`endif
