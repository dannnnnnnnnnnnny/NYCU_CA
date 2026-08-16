//========================================================================
// Lab 1 - Three Input Iterative Mul Unit (a*b*c -> 96-bit)
// Reuses your imuldiv_IntMulBooth (signed 32x32 -> 64) exactly as-is
//========================================================================

`ifndef RISCV_INT_MULDIV_THREEINPUT_V
`define RISCV_INT_MULDIV_THREEINPUT_V

`include "imuldiv-IntMulBooth.v"

module imuldiv_IntMulThreeInput
(
  input         clk,
  input         reset,

  input   [2:0] muldivreq_msg_fn,   // 保留，這版只做乘法
  input  [31:0] muldivreq_msg_a,
  input  [31:0] muldivreq_msg_b,
  input  [31:0] muldivreq_msg_c,
  input         muldivreq_val,
  output        muldivreq_rdy,

  output [95:0] muldivresp_msg_result,
  output        muldivresp_val,
  input         muldivresp_rdy
);

  // ---------------------------
  // 輸入暫存
  // ---------------------------
  reg [31:0] A, B, C;

  // ---------------------------
  // Booth 乘法器介面訊號（完全依你的模組）
  // ---------------------------
  reg  [31:0] mul0_a, mul0_b;
  wire [63:0] mul0_res;
  reg         mul0_req_val;
  wire        mul0_req_rdy;
  wire        mul0_resp_val;
  reg         mul0_resp_rdy;

  reg  [31:0] mul1_a, mul1_b;
  wire [63:0] mul1_res;
  reg         mul1_req_val;
  wire        mul1_req_rdy;
  wire        mul1_resp_val;
  reg         mul1_resp_rdy;

  // 例化 Booth 乘法器（介面名稱逐一對齊）
  imuldiv_IntMulBooth u_mul0 (
    .clk                (clk),
    .reset              (reset),
    .mulreq_msg_a       (mul0_a),
    .mulreq_msg_b       (mul0_b),
    .mulresp_msg_result (mul0_res),
    .mulreq_val         (mul0_req_val),
    .mulreq_rdy         (mul0_req_rdy),
    .mulresp_val        (mul0_resp_val),
    .mulresp_rdy        (mul0_resp_rdy)
  );

  imuldiv_IntMulBooth u_mul1 (
    .clk                (clk),
    .reset              (reset),
    .mulreq_msg_a       (mul1_a),
    .mulreq_msg_b       (mul1_b),
    .mulresp_msg_result (mul1_res),
    .mulreq_val         (mul1_req_val),
    .mulreq_rdy         (mul1_req_rdy),
    .mulresp_val        (mul1_resp_val),
    .mulresp_rdy        (mul1_resp_rdy)
  );

  // ---------------------------
  // 中間結果
  // ---------------------------
  reg [31:0] ab_lo, ab_hi;
  reg signed [63:0] lc_mul_lo31;  // (lo31 * C) from Booth
  reg signed [63:0] lc64;         // lc = (lo31*C) + (ab_lo[31] ? C<<31 : 0)
  reg signed [63:0] hc64;         // hc = (ab_hi * C) from Booth
  reg signed [95:0] result96;

  reg lo_req_fired, hi_req_fired;
  reg lo_resp_done, hi_resp_done;

  // ---------------------------
  // FSM
  // ---------------------------
  localparam S_IDLE    = 4'd0;
  localparam S_AB_REQ  = 4'd1;
  localparam S_AB_WAIT = 4'd2;
  localparam S_AB_SAVE = 4'd3;
  localparam S_LH_REQ  = 4'd4;
  localparam S_LH_WAIT = 4'd5;
  localparam S_LC_FIX  = 4'd6;
  localparam S_ADD96   = 4'd7;
  localparam S_DONE    = 4'd8;

  reg [3:0] state, state_n;

  // 對外握手：在 IDLE 才 rdy，在 DONE 才 val
  assign muldivreq_rdy         = (state == S_IDLE);
  assign muldivresp_val        = (state == S_DONE);
  assign muldivresp_msg_result = result96;

  // 狀態暫存
  always @(posedge clk or posedge reset) begin
    if (reset) state <= S_IDLE;
    else       state <= state_n;
  end

  // 次態與輸出邏輯
  always @(*) begin
    // 預設
    state_n          = state;

    mul0_a           = 32'd0;
    mul0_b           = 32'd0;
    mul0_req_val     = 1'b0;
    mul0_resp_rdy    = 1'b0;

    mul1_a           = 32'd0;
    mul1_b           = 32'd0;
    mul1_req_val     = 1'b0;
    mul1_resp_rdy    = 1'b0;

    case (state)
      // 取輸入
      S_IDLE: begin
        if (muldivreq_val && muldivreq_rdy) begin
          state_n = S_AB_REQ;
        end
      end

      // A * B
      S_AB_REQ: begin
        mul0_a         = A;
        mul0_b         = B;
        mul0_req_val   = 1'b1;   // fire request
        if (mul0_req_rdy)
          state_n = S_AB_WAIT;
      end

      S_AB_WAIT: begin
        mul0_a          = A;
        mul0_b          = B;
        mul0_resp_rdy   = 1'b1;  // accept result
        if (mul0_resp_val)
          state_n = S_AB_SAVE;
      end

      S_AB_SAVE: begin
        // 在時脈區塊存 ab_lo / ab_hi
        state_n = S_LH_REQ;
      end

      // (lo31 * C) 與 (hi32 * C) 並行送出
      S_LH_REQ: begin
        mul0_a         = {1'b0, ab_lo[30:0]};
        mul0_b         = C;
        mul1_a         = ab_hi;
        mul1_b         = C;
        mul0_req_val   = ~lo_req_fired;
        mul1_req_val   = ~hi_req_fired;
        if (lo_req_fired && hi_req_fired)
          state_n = S_LH_WAIT;
      end

      S_LH_WAIT: begin
        mul0_resp_rdy   = ~lo_resp_done;
        mul1_resp_rdy   = ~hi_resp_done;
        if (lo_resp_done && hi_resp_done)
          state_n = S_LC_FIX;
      end

      // lc += (ab_lo[31] ? (C<<31) : 0)
      S_LC_FIX: begin
        state_n = S_ADD96;
      end

      // 96-bit 組合： signext(hc)<<32 + signext(lc)
      S_ADD96: begin
        state_n = S_DONE;
      end

      // 等待外部取走
      S_DONE: begin
        if (muldivresp_rdy)
          state_n = S_IDLE;
      end

      default: state_n = S_IDLE;
    endcase
  end

  // 時脈區塊：資料暫存與輸入鎖存
  always @(posedge clk or posedge reset) begin
    if (reset) begin
      A <= 32'd0; B <= 32'd0; C <= 32'd0;
      ab_lo <= 32'd0; ab_hi <= 32'd0;
      lc_mul_lo31 <= 64'sd0; lc64 <= 64'sd0;
      hc64 <= 64'sd0;
      result96 <= 96'sd0;
      lo_req_fired <= 1'b0; hi_req_fired <= 1'b0;
      lo_resp_done <= 1'b0; hi_resp_done <= 1'b0;
    end
    else begin
      case (state)
        S_IDLE: begin
          if (muldivreq_val && muldivreq_rdy) begin
            A <= muldivreq_msg_a;
            B <= muldivreq_msg_b;
            C <= muldivreq_msg_c;
            lo_req_fired <= 1'b0;
            hi_req_fired <= 1'b0;
            lo_resp_done <= 1'b0;
            hi_resp_done <= 1'b0;
          end
        end
        S_AB_SAVE: begin
          ab_lo <= mul0_res[31:0];
          ab_hi <= mul0_res[63:32];
        end
        S_LH_REQ: begin
          if (mul0_req_val && mul0_req_rdy)
            lo_req_fired <= 1'b1;
          if (mul1_req_val && mul1_req_rdy)
            hi_req_fired <= 1'b1;
        end
        S_LH_WAIT: begin
          if (mul0_resp_val && mul0_resp_rdy) begin
            lc_mul_lo31 <= mul0_res; // (lo31*C)
            lo_resp_done <= 1'b1;
          end
          if (mul1_resp_val && mul1_resp_rdy) begin
            hc64 <= mul1_res;       // (hi*C)
            hi_resp_done <= 1'b1;
          end
        end
        S_LC_FIX: begin
          // lc = (lo31*C) + (ab_lo[31] ? (C<<31) : 0)
          lc64 <= lc_mul_lo31
                 + (ab_lo[31]
                      ? ($signed({ {32{C[31]}}, C }) <<< 31)
                      : 64'sd0);
        end
        S_ADD96: begin
          // 組 96 位： signext(hc64)<<32 + signext(lc64)
          result96 <= ($signed({ {32{hc64[63]}}, hc64 }) <<< 32)
                    +  $signed({ {32{lc64[63]}}, lc64 });
        end
      endcase
    end
  end

endmodule

`endif
