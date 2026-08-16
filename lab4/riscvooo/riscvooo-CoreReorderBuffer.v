//=========================================================================
// 5-Stage RISCV Reorder Buffer
//=========================================================================

`ifndef RISCV_CORE_REORDERBUFFER_V
`define RISCV_CORE_REORDERBUFFER_V

`include "riscvooo-InstMsg.v"

module riscv_CoreReorderBuffer
(
  input               clk,
  input               reset,

  input               rob_alloc_req_val,
  output              rob_alloc_req_rdy, 
  input  [ 4:0]       rob_alloc_req_preg,
  output [`LOG_S-1:0] rob_alloc_resp_slot,

  input               rob_fill_val,  
  input  [`LOG_S-1:0] rob_fill_slot,

  output              rob_commit_wen,
  output [`LOG_S-1:0] rob_commit_slot,
  output [ 4:0]       rob_commit_rf_waddr
);
  localparam integer ROB_SLOTS = `SLOTS;

  reg [`LOG_S-1:0] head_ptr;
  reg [`LOG_S-1:0] tail_ptr;

  reg              entry_valid   [0:ROB_SLOTS-1];
  reg              entry_pending [0:ROB_SLOTS-1];
  reg [ 4:0]       entry_preg    [0:ROB_SLOTS-1];

  integer idx;

  wire head_valid     = entry_valid[head_ptr];
  wire head_pending   = entry_pending[head_ptr];
  wire commit_fire    = head_valid && !head_pending;
  wire alloc_fire     = rob_alloc_req_val && rob_alloc_req_rdy;
  wire tail_slot_busy = entry_valid[tail_ptr];
  wire rob_full       = tail_slot_busy && !(commit_fire && (tail_ptr == head_ptr));

  assign rob_alloc_req_rdy   = !rob_full || commit_fire;
  assign rob_alloc_resp_slot = tail_ptr;

  assign rob_commit_wen      = commit_fire;
  assign rob_commit_slot     = head_ptr;
  assign rob_commit_rf_waddr = entry_preg[head_ptr];

  always @(posedge clk) begin
    if (reset) begin
      head_ptr  <= {`LOG_S{1'b0}};
      tail_ptr  <= {`LOG_S{1'b0}};
      for (idx = 0; idx < ROB_SLOTS; idx = idx + 1) begin
        entry_valid[idx]   <= 1'b0;
        entry_pending[idx] <= 1'b0;
        entry_preg[idx]    <= 5'b0;
      end
    end else begin
      if (rob_fill_val)
        entry_pending[rob_fill_slot] <= 1'b0;

      if (commit_fire) begin
        entry_valid[head_ptr]   <= 1'b0;
        entry_pending[head_ptr] <= 1'b0;
        head_ptr                <= head_ptr + 1'b1;
      end

      if (alloc_fire) begin
        entry_valid[tail_ptr]   <= 1'b1;
        entry_pending[tail_ptr] <= 1'b1;
        entry_preg[tail_ptr]    <= rob_alloc_req_preg;
        tail_ptr                <= tail_ptr + 1'b1;
      end
    end
  end
endmodule

`endif
