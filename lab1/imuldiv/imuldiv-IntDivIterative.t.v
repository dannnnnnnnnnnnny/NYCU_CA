//========================================================================
// Test for Div Unit (signed + unsigned)
//========================================================================

`include "imuldiv-DivReqMsg.v"
`include "imuldiv-IntDivIterative.v"
`include "vc-TestSource.v"
`include "vc-TestSink.v"
`include "vc-Test.v"

// Helper ---------------------------------------------------------------

module imuldiv_IntDivIterative_helper
(
  input       clk,
  input       reset,
  output      done
);

  // func(1b) | a(32b) | b(32b)  => 65b
  wire [64:0] src_msg;
  wire        src_msg_fn;
  wire [31:0] src_msg_a;
  wire [31:0] src_msg_b;
  wire        src_val;
  wire        src_rdy;
  wire        src_done;

  wire [63:0] sink_msg; // {rem[31:0], quo[31:0]}
  wire        sink_val;
  wire        sink_rdy;
  wire        sink_done;

  assign done = src_done && sink_done;

  vc_TestSource#(65,2) src
  (
    .clk   (clk),
    .reset (reset),
    .bits  (src_msg),
    .val   (src_val),
    .rdy   (src_rdy),
    .done  (src_done)
  );

  imuldiv_DivReqMsgFromBits msgfrombits
  (
    .bits (src_msg),
    .func (src_msg_fn),
    .a    (src_msg_a),
    .b    (src_msg_b)
  );

  imuldiv_IntDivIterative idiv
  (
    .clk                 (clk),
    .reset               (reset),
    .divreq_msg_fn       (src_msg_fn),
    .divreq_msg_a        (src_msg_a),
    .divreq_msg_b        (src_msg_b),
    .divreq_val          (src_val),
    .divreq_rdy          (src_rdy),
    .divresp_msg_result  (sink_msg),
    .divresp_val         (sink_val),
    .divresp_rdy         (sink_rdy)
  );

  vc_TestSink#(65,2) sink
  (
    .clk   (clk),
    .reset (reset),
    .bits  (sink_msg),
    .val   (sink_val),
    .rdy   (sink_rdy),
    .done  (sink_done)
  );

endmodule

// Main Tester ----------------------------------------------------------

module tester;

  // VCD Dump
  initial begin
    $dumpfile("imuldiv-IntDivIterative.vcd");
    $dumpvars;
  end

  `VC_TEST_SUITE_BEGIN( "imuldiv-IntDivIterative" )

  reg  t0_reset = 1'b1;
  wire t0_done;

  imuldiv_IntDivIterative_helper t0
  (
    .clk   (clk),
    .reset (t0_reset),
    .done  (t0_done)
  );

  // --------------------------------------------------------------------
  // Test Case 1: SIGNED div/rem  (func = 1)
  // --------------------------------------------------------------------
  `VC_TEST_CASE_BEGIN( 1, "div/rem (signed)" )
  begin
    // NOTE: 64'h{remainder, quotient}; 前導 1_ = 有號運算 (查看imuldiv-DivReqMsg.v)
    t0.src.m[ 0] = 65'h1_00000000_00000001; t0.sink.m[ 0] = 64'h00000000_00000000;
    t0.src.m[ 1] = 65'h1_00000001_00000001; t0.sink.m[ 1] = 64'h00000000_00000001;
    t0.src.m[ 2] = 65'h1_ffffffff_00000001; t0.sink.m[ 2] = 64'h00000000_ffffffff;
    t0.src.m[ 3] = 65'h1_00000001_ffffffff; t0.sink.m[ 3] = 64'h00000000_ffffffff;
    t0.src.m[ 4] = 65'h1_ffffffff_ffffffff; t0.sink.m[ 4] = 64'h00000000_00000001;
    t0.src.m[ 5] = 65'h1_00000008_00000003; t0.sink.m[ 5] = 64'h00000002_00000002;
    t0.src.m[ 6] = 65'h1_fffffff8_00000008; t0.sink.m[ 6] = 64'h00000000_ffffffff;
    t0.src.m[ 7] = 65'h1_fffffff8_fffffff8; t0.sink.m[ 7] = 64'h00000000_00000001;
    t0.src.m[ 8] = 65'h1_7fffffff_7fffffff; t0.sink.m[ 8] = 64'h00000000_00000001;
    t0.src.m[ 9] = 65'h1_80000000_80000000; t0.sink.m[ 9] = 64'h00000000_00000001;
    t0.src.m[10] = 65'h1_80000000_00000003; t0.sink.m[10] = 64'hfffffffe_d5555556;
    t0.src.m[11] = 65'h1_80000000_ffffffff; t0.sink.m[11] = 64'h00000000_80000000;
    t0.src.m[12] = 65'h1_00000002_80000000; t0.sink.m[12] = 64'h00000002_00000000;
    t0.src.m[13] = 65'h1_80000001_00000002; t0.sink.m[13] = 64'hffffffff_c0000001;
    t0.src.m[14] = 65'h1_7fffffff_ffffffff; t0.sink.m[14] = 64'h00000000_80000001;
    t0.src.m[15] = 65'h1_ffffffff_7fffffff; t0.sink.m[15] = 64'hffffffff_00000000;
    t0.src.m[16] = 65'h1_12345678_00001000; t0.sink.m[16] = 64'h00000678_00012345;
    t0.src.m[17] = 65'h1_f2345678_00001000; t0.sink.m[17] = 64'hfffff678_ffff2346;
    t0.src.m[18] = 65'h1_80000000_00000002; t0.sink.m[18] = 64'h00000000_c0000000;
    t0.src.m[19] = 65'h1_00000005_fffffffe; t0.sink.m[19] = 64'h00000001_fffffffe;
    t0.src.m[20] = 65'h1_fffffff9_00000002; t0.sink.m[20] = 64'hffffffff_fffffffd;
    
    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #200000; `VC_TEST_CHECK( "Is sink finished?", t0_done )
  end
  `VC_TEST_CASE_END

  // --------------------------------------------------------------------
  // Test Case 2: UNSIGNED divu/remu  (func = 0)
  // --------------------------------------------------------------------
  `VC_TEST_CASE_BEGIN( 2, "divu/remu (unsigned)" )
  begin
    // NOTE: 64'h{remainder, quotient}; 前導 0_ = 無號運算 (查看imuldiv-DivReqMsg.v)
    t0.src.m[ 0] = 65'h0_00000000_00000001; t0.sink.m[ 0] = 64'h00000000_00000000;
    t0.src.m[ 1] = 65'h0_00000001_00000001; t0.sink.m[ 1] = 64'h00000000_00000001;
    t0.src.m[ 2] = 65'h0_00000032_00000222; t0.sink.m[ 2] = 64'h00000032_00000000;
    t0.src.m[ 3] = 65'h0_00000222_00000032; t0.sink.m[ 3] = 64'h0000002e_0000000a;
    t0.src.m[ 4] = 65'h0_0a01b044_0000b14a; t0.sink.m[ 4] = 64'h00000006_00000e73;
    t0.src.m[ 5] = 65'h0_deadbeef_0000beef; t0.sink.m[ 5] = 64'h0000227f_00012a90;  // X
    t0.src.m[ 6] = 65'h0_f5fe4fbc_00004eb6; t0.sink.m[ 6] = 64'h000006f0_00032012;  // X
    t0.src.m[ 7] = 65'h0_ffffffff_80000000; t0.sink.m[ 7] = 64'h7fffffff_00000001;  // X
    t0.src.m[ 8] = 65'h0_ffffffff_00000002; t0.sink.m[ 8] = 64'h00000001_7fffffff;  // X
    t0.src.m[ 9] = 65'h0_80000000_00000002; t0.sink.m[ 9] = 64'h00000000_40000000;  // X
    t0.src.m[10] = 65'h0_7fffffff_00000002; t0.sink.m[10] = 64'h00000001_3fffffff;  
    t0.src.m[11] = 65'h0_80000000_7fffffff; t0.sink.m[11] = 64'h00000001_00000001;  // X
    t0.src.m[12] = 65'h0_12345678_9abcdef0; t0.sink.m[12] = 64'h12345678_00000000;
    t0.src.m[13] = 65'h0_fffffffe_0000ffff; t0.sink.m[13] = 64'h0000fffe_00010000;  // X
    t0.src.m[14] = 65'h0_00ff00ff_000000ff; t0.sink.m[14] = 64'h00000000_00010001;
    t0.src.m[15] = 65'h0_40000000_00000010; t0.sink.m[15] = 64'h00000000_04000000;
    t0.src.m[16] = 65'h0_ffffffff_ffffffff; t0.sink.m[16] = 64'h00000000_00000001;
    t0.src.m[17] = 65'h0_00010000_00000003; t0.sink.m[17] = 64'h00000001_00005555;
    t0.src.m[18] = 65'h0_80000001_00007fff; t0.sink.m[18] = 64'h00000003_00010002;  // X
    t0.src.m[19] = 65'h0_7fffffff_7ffffffe; t0.sink.m[19] = 64'h00000001_00000001;
    

    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #200000; `VC_TEST_CHECK( "Is sink finished?", t0_done )
  end
  `VC_TEST_CASE_END

  `VC_TEST_SUITE_END( 2 )

endmodule
