//========================================================================
// Lab 1 - Iterative Mul Unit
//========================================================================

`ifndef RISCV_INT_MUL_ITERATIVE_V
`define RISCV_INT_MUL_ITERATIVE_V


// 在 Verilog 裡，第一個模組通常就是這個硬體單元跟外界互動的介面。
module imuldiv_IntMulIterative  // 把工作丟給 Dpath 與 Ctrl 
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

  // ---- Ctrl <-> Dpath 控制/狀態 ----
  wire a_mux_sel, a_reg_en;
  wire b_mux_sel, b_reg_en;
  wire add_mux_sel, result_mux_sel, result_reg_en;
  wire sign_mux_sel, sign_reg_en;
  wire counter_mux_sel,  counter_reg_en;

  wire b_lsb, is_result_signed;
  wire [4:0] counter_value;

  // ---- Datapath ----
  imuldiv_IntMulIterativeDpath dpath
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
    .result_mux_sel     (result_mux_sel),
    .result_reg_en      (result_reg_en),
    .add_mux_sel        (add_mux_sel),
    .sign_mux_sel       (sign_mux_sel),
    .sign_reg_en        (sign_reg_en),
    .counter_mux_sel    (counter_mux_sel),
    .counter_reg_en     (counter_reg_en),

    .b_lsb              (b_lsb),
    .counter_value      (counter_value),
    .is_result_signed   (is_result_signed)
  );

  // ---- Control ----
  imuldiv_IntMulIterativeCtrl ctrl
  (
    .clk                (clk),
    .reset              (reset),
    .mulreq_val         (mulreq_val),
    .mulreq_rdy         (mulreq_rdy),
    .mulresp_val        (mulresp_val),
    .mulresp_rdy        (mulresp_rdy),

    .a_mux_sel          (a_mux_sel),
    .a_reg_en           (a_reg_en),
    .b_mux_sel          (b_mux_sel),
    .b_reg_en           (b_reg_en),
    .result_mux_sel     (result_mux_sel),
    .result_reg_en      (result_reg_en),
    .add_mux_sel        (add_mux_sel),
    .sign_mux_sel       (sign_mux_sel),
    .sign_reg_en        (sign_reg_en),
    .counter_mux_sel    (counter_mux_sel),
    .counter_reg_en     (counter_reg_en),

    .b_lsb              (b_lsb),
    .counter_value      (counter_value),
    .is_result_signed   (is_result_signed)
  );

endmodule

//------------------------------------------------------------------------
// Datapath
//------------------------------------------------------------------------

module imuldiv_IntMulIterativeDpath
(
  input         clk,
  input         reset,

  input  [31:0] mulreq_msg_a,       // Operand A
  input  [31:0] mulreq_msg_b,       // Operand B
  output [63:0] mulresp_msg_result, // Result of operation

  // from control module
  input         a_mux_sel,       // A path
  input         a_reg_en,        // A path
  input         b_mux_sel,       // B path
  input         b_reg_en,        // B path
  input         add_mux_sel,     // Add path 
  input         result_mux_sel,  // Add path
  input         result_reg_en,   // Add path
  input         counter_mux_sel, // counter path
  input         counter_reg_en,  // counter path
  input         sign_reg_en,     // sign path
  input         sign_mux_sel,    // output path

  // to control module
  output        b_lsb,
  output [4:0]  counter_value,
  output        is_result_signed

);

  //----------------------------------------------------------------------
  // A path
  //----------------------------------------------------------------------
  wire a_sign = mulreq_msg_a[31];
  wire [63:0] unsigned_a  = { 32'b0 , ( a_sign ) ? (~mulreq_msg_a + 32'd1) : mulreq_msg_a };

  reg  [63:0] a_reg;
  wire [63:0] a_shift_out = ( a_reg << 1 );
  wire [63:0] a_mux_out   = ( a_mux_sel ) ? a_shift_out : unsigned_a;
  
  always @(posedge clk or posedge reset) begin  // clock 來，存值到 A 暫存器
    if (reset) begin
      a_reg <= 64'd0;
    end else if (a_reg_en) begin
      a_reg <= a_mux_out; 
    end
  end


  //----------------------------------------------------------------------
  // B path
  //----------------------------------------------------------------------
  wire b_sign = mulreq_msg_b[31];
  wire [31:0] unsigned_b = ( b_sign ) ? (~mulreq_msg_b + 32'd1) : mulreq_msg_b;

  reg  [31:0] b_reg;
  wire [31:0] b_shift_out = ( b_reg >> 1 );
  wire [31:0] b_mux_out   = ( b_mux_sel ) ? b_shift_out : unsigned_b;

  
  always @(posedge clk or posedge reset) begin  // clock 來，存值到 B 暫存器
    if (reset) begin
      b_reg <= 32'd0;
    end else if (b_reg_en) begin
      b_reg <= b_mux_out; 
    end
  end
  
  assign b_lsb = b_reg[0];


  //----------------------------------------------------------------------
  // Add path
  //----------------------------------------------------------------------
  reg  [63:0] result_reg;
  wire [63:0] add_mux_out = 
      ( add_mux_sel ) ? ( a_reg + result_reg ) : result_reg; // 選擇要不要加 A
  wire [63:0] result_mux_out = 
      ( result_mux_sel ) ? add_mux_out : 64'd0;              // 選擇要不要初始化成 0
  
  always @(posedge clk or posedge reset) begin  // clock 來，存值到 Result 暫存器
    if (reset) begin
      result_reg <= 64'd0;
    end else if (result_reg_en) begin 
      result_reg <= result_mux_out; 
    end
  end


  //----------------------------------------------------------------------
  // counter path
  //----------------------------------------------------------------------
  reg  [4:0] counter_reg;  // 5 bits，載入 31 後一路遞減至 0，總共 32 次
  wire [4:0] counter_mux_out = 
      ( counter_mux_sel ) ? ( counter_reg - 5'd1 ) : 5'd31; // 選擇要不要初始化成 31

  always @(posedge clk or posedge reset) begin  // clock 來，存值到 Counter 暫存器
    if (reset) begin
      counter_reg <= 5'd0;
    end else if (counter_reg_en) begin 
      counter_reg <= counter_mux_out; 
    end
  end
  
  assign counter_value = counter_reg;


  //----------------------------------------------------------------------
  // sign path
  //----------------------------------------------------------------------
  reg  sign_reg;
  always @(posedge clk or posedge reset) begin  // clock 來，存值到 Sign 暫存器
    if (reset) begin
      sign_reg <= 1'b0;
    end else if (sign_reg_en) begin 
      sign_reg <= a_sign ^ b_sign; 
    end
  end

  assign is_result_signed = sign_reg;

  //----------------------------------------------------------------------
  // output path
  //----------------------------------------------------------------------
  assign mulresp_msg_result = 
      ( sign_mux_sel ) ? (~result_reg + 64'd1) : result_reg;


endmodule


//------------------------------------------------------------------------
// Control Logic
//------------------------------------------------------------------------

module imuldiv_IntMulIterativeCtrl
(
  input         clk,
  input         reset,

  // handshake signals  // 乘法器為 response 端
  input         mulreq_val,
  output        mulreq_rdy,
  output        mulresp_val,
  input         mulresp_rdy,

  // from datapath
  input         b_lsb,
  input [4:0]   counter_value,
  input         is_result_signed,

  // from control module
  output        a_mux_sel,       // A path
  output        a_reg_en,        // A path
  output        b_mux_sel,       // B path
  output        b_reg_en,        // B path
  output        add_mux_sel,     // Add path 
  output        result_mux_sel,  // Add path
  output        result_reg_en,   // Add path
  output        counter_mux_sel, // counter path
  output        counter_reg_en,  // counter path
  output        sign_reg_en,     // sign path
  output        sign_mux_sel     // output path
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

  reg a_mux_sel_r, a_reg_en_r;              
  reg b_mux_sel_r, b_reg_en_r;              
  reg add_mux_sel_r, result_mux_sel_r, result_reg_en_r;
  reg counter_mux_sel_r,  counter_reg_en_r; 
  reg sign_reg_en_r;
  reg sign_mux_sel_r;
  
  reg mulreq_rdy_r,   mulresp_val_r;

  always @(*) begin

    // 給予預設值，避免產生 Latch
    a_mux_sel_r       = 1'b0;  
    a_reg_en_r        = 1'b0;  
    b_mux_sel_r       = 1'b0; 
    b_reg_en_r        = 1'b0;  
    add_mux_sel_r     = 1'b0;   
    result_mux_sel_r  = 1'b0;  
    result_reg_en_r   = 1'b0;  
    counter_mux_sel_r = 1'b0;
    counter_reg_en_r  = 1'b0;  
    sign_reg_en_r     = 1'b0;  
    sign_mux_sel_r    = 1'b0;  

    mulreq_rdy_r      = 1'b0;   // 不可以接收資料
    mulresp_val_r     = 1'b0;   // 不可以輸出資料
    state_n           = state;  // 預設為原狀態

    case (state)
    
      ST_IDLE: begin

        // ST_IDLE
        mulreq_rdy_r  = 1'b1;    // 可以接收資料
        mulresp_val_r = 1'b0;    // 不可以輸出資料
        state_n       = state;   // 維持原狀態

        // transition to ST_CALC state
        if ( req_fire ) begin  // 輸入資料有效且可以資料資料
          // 設定好下一個狀態預設的 control signals
          a_mux_sel_r       = 1'b0;    // A path: 選擇輸入的 A
          a_reg_en_r        = 1'b1;    // A path: 啟用 A 暫存器
          b_mux_sel_r       = 1'b0;    // B path: 選擇輸入的 B
          b_reg_en_r        = 1'b1;    // B path: 啟用 B 暫存器
          result_mux_sel_r  = 1'b0;    // Add path: 初始化 Result 為 0
          result_reg_en_r   = 1'b1;    // Add path: 啟用 Result 暫存器
          counter_mux_sel_r = 1'b0;    // counter path: 初始化 Counter 為 31
          counter_reg_en_r  = 1'b1;    // counter path: 啟用 Counter 暫存器
          sign_reg_en_r     = 1'b1;      // sign path: 啟用 sign 暫存器 

          mulreq_rdy_r      = 1'b1;    // 不可以接收資料
          mulresp_val_r     = 1'b0;    // 不可以輸出資料
          state_n           = ST_CALC; // 設定下一個狀態為計算狀態
        end
      end

      ST_CALC: begin
          
        // ST_CALC
        a_mux_sel_r       = 1'b1;      // A path: A 左移 1
        a_reg_en_r        = 1'b1;      // A path: 啟用 A 暫存器
        b_mux_sel_r       = 1'b1;      // B path: B 右移 1
        b_reg_en_r        = 1'b1;      // B path: 啟用 B 暫存器
        result_mux_sel_r  = 1'b1;      // Add path: 不初始化 Result 為 0
        result_reg_en_r   = 1'b1;      // Add path: 啟用 Result 暫存器
        add_mux_sel_r     = b_lsb;     // Add path: 根據 B 的 LSB 決定是否加 A
        counter_mux_sel_r = 1'b1;      // counter path: Counter 減 1
        counter_reg_en_r  = 1'b1;      // counter path: 啟用 Counter 暫存器
        // sign_reg_en_r     = 1'b1;      // sign path: 啟用 sign 暫存器 

        mulreq_rdy_r      = 1'b0;      // 不可以接收資料
        mulresp_val_r     = 1'b0;      // 不可以輸出資料
        state_n           = ST_CALC;   // 維持原狀態

        // transition to ST_DONE state
        if ( counter_value == 5'd0 ) begin // 計算完了
          mulreq_rdy_r    = 1'b0;    // 不可以接收資料
          mulresp_val_r   = 1'b0;    // 不可以輸出資料
          state_n         = ST_DONE; // 下一個狀態為完成狀態
        end
      end

      ST_DONE: begin

        // ST_DONE
        sign_mux_sel_r  = is_result_signed; // output path: 根據 sign bit 決定是否要取負
        mulreq_rdy_r  = 1'b0;    // 可以接收資料
        mulresp_val_r = 1'b1;    // 可以輸出資料
        state_n       = ST_DONE; // 維持原狀態

        // transition to ST_IDLE state
        if ( resp_fire ) begin // 輸出資料有效且可以輸出資料
          mulreq_rdy_r  = 1'b0;    // 可以接收資料
          mulresp_val_r = 1'b1;    // 不可以輸出資料
          state_n       = ST_IDLE; // 下一個狀態為閒置狀態
        end
      end

    endcase
    
  end

  // 指派輸出
  assign a_mux_sel       = a_mux_sel_r;
  assign a_reg_en        = a_reg_en_r;
  assign b_mux_sel       = b_mux_sel_r;
  assign b_reg_en        = b_reg_en_r;
  assign result_mux_sel  = result_mux_sel_r;
  assign result_reg_en   = result_reg_en_r;
  assign add_mux_sel     = add_mux_sel_r;
  assign counter_mux_sel = counter_mux_sel_r;
  assign counter_reg_en  = counter_reg_en_r;
  assign sign_reg_en     = sign_reg_en_r;
  assign sign_mux_sel    = sign_mux_sel_r;

  assign mulreq_rdy      = mulreq_rdy_r;
  assign mulresp_val     = mulresp_val_r;

endmodule

`endif
