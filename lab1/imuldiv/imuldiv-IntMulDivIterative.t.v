//========================================================================
// Test for Mul/Div Unit (mul, packed div/rem, packed divu/remu, mixed)
//========================================================================

`include "imuldiv-MulDivReqMsg.v"
`include "imuldiv-IntMulDivIterative.v"
`include "vc-TestSource.v"
`include "vc-TestSink.v"
`include "vc-Test.v"

//------------------------------------------------------------------------
// Helper Module
//------------------------------------------------------------------------

module imuldiv_IntMulDivIterative_helper
(
  input       clk,
  input       reset,
  output      done
);

  wire [66:0] src_msg;
  wire  [2:0] src_msg_fn;
  wire [31:0] src_msg_a;
  wire [31:0] src_msg_b;
  wire        src_val;
  wire        src_rdy;
  wire        src_done;

  wire [63:0] sink_msg;
  wire        sink_val;
  wire        sink_rdy;
  wire        sink_done;

  assign done = src_done && sink_done;

  vc_TestSource#(67,4) src
  (
    .clk   (clk),
    .reset (reset),
    .bits  (src_msg),
    .val   (src_val),
    .rdy   (src_rdy),
    .done  (src_done)
  );

  imuldiv_MulDivReqMsgFromBits msgfrombits
  (
    .bits (src_msg),
    .func (src_msg_fn),
    .a    (src_msg_a),
    .b    (src_msg_b)
  );

  imuldiv_IntMulDivIterative imuldiv
  (
    .clk                   (clk),
    .reset                 (reset),
    .muldivreq_msg_fn      (src_msg_fn),
    .muldivreq_msg_a       (src_msg_a),
    .muldivreq_msg_b       (src_msg_b),
    .muldivreq_val         (src_val),
    .muldivreq_rdy         (src_rdy),
    .muldivresp_msg_result (sink_msg),
    .muldivresp_val        (sink_val),
    .muldivresp_rdy        (sink_rdy)
  );

  vc_TestSink#(64,4) sink
  (
    .clk   (clk),
    .reset (reset),
    .bits  (sink_msg),
    .val   (sink_val),
    .rdy   (sink_rdy),
    .done  (sink_done)
  );

endmodule

//------------------------------------------------------------------------
// Main Tester Module
//------------------------------------------------------------------------

module tester;

  // VCD Dump
  initial begin
    $dumpfile("imuldiv-IntMulDivIterative.vcd");
    $dumpvars;
  end

  `VC_TEST_SUITE_BEGIN( "imuldiv-IntMulDivIterative" )

  reg  t0_reset = 1'b1;
  wire t0_done;

  imuldiv_IntMulDivIterative_helper t0
  (
    .clk   (clk),
    .reset (t0_reset),
    .done  (t0_done)
  );

  // ---------------------------------------------------------------------
  // Case 1: MUL (signed 32x32 -> 64)
  // ---------------------------------------------------------------------
  
  `VC_TEST_CASE_BEGIN( 1, "mul" )
  `VC_TEST_CASE_INIT(67, 64)
  begin
    
    t0.src.m[0]  = 67'h0_00000000_00000000; t0.sink.m[0]  = 64'h00000000_00000000;
    t0.src.m[1]  = 67'h0_00000001_00000001; t0.sink.m[1]  = 64'h00000000_00000001;
    t0.src.m[2]  = 67'h0_ffffffff_00000001; t0.sink.m[2]  = 64'hffffffff_ffffffff;
    t0.src.m[3]  = 67'h0_00000001_ffffffff; t0.sink.m[3]  = 64'hffffffff_ffffffff;
    t0.src.m[4]  = 67'h0_ffffffff_ffffffff; t0.sink.m[4]  = 64'h00000000_00000001;
    t0.src.m[5]  = 67'h0_00000008_00000003; t0.sink.m[5]  = 64'h00000000_00000018;
    t0.src.m[6]  = 67'h0_fffffff8_00000008; t0.sink.m[6]  = 64'hffffffff_ffffffc0;
    t0.src.m[7]  = 67'h0_fffffff8_fffffff8; t0.sink.m[7]  = 64'h00000000_00000040;
    t0.src.m[8]  = 67'h0_0deadbee_10000000; t0.sink.m[8]  = 64'h00deadbe_e0000000;
    t0.src.m[9]  = 67'h0_deadbeef_10000000; t0.sink.m[9]  = 64'hfdeadbee_f0000000;
    t0.src.m[10] = 67'h0_7fffffff_7fffffff; t0.sink.m[10] = 64'h3fffffff_00000001;
    t0.src.m[11] = 67'h0_80000000_80000000; t0.sink.m[11] = 64'h40000000_00000000;
    t0.src.m[12] = 67'h0_80000000_00000002; t0.sink.m[12] = 64'hffffffff_00000000;
    t0.src.m[13] = 67'h0_7fffffff_00000002; t0.sink.m[13] = 64'h00000000_fffffffe;
    t0.src.m[14] = 67'h0_ffffffff_80000000; t0.sink.m[14] = 64'h00000000_80000000;
    t0.src.m[15] = 67'h0_00010000_00010000; t0.sink.m[15] = 64'h00000001_00000000;
    t0.src.m[16] = 67'h0_00010001_00010001; t0.sink.m[16] = 64'h00000001_00020001;
    t0.src.m[17] = 67'h0_12345678_9abcdef0; t0.sink.m[17] = 64'hf8cc93d6_242d2080;
    t0.src.m[18] = 67'h0_ffffffff_00000005; t0.sink.m[18] = 64'hffffffff_fffffffb;
    t0.src.m[19] = 67'h0_fffffffe_7fffffff; t0.sink.m[19] = 64'hffffffff_00000002;
    
    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #200000; `VC_TEST_CHECK( "Is sink finished?", t0_done )
  end
  `VC_TEST_CASE_END
  
  // ---------------------------------------------------------------------
  // Case 2: div/rem (SIGNED, packed as {remainder, quotient})
  // func = 1
  // ---------------------------------------------------------------------

  `VC_TEST_CASE_BEGIN( 2, "div/rem (signed, packed)" )
  `VC_TEST_CASE_INIT(67, 64)
  begin
    
    t0.src.m[ 0] = 67'h1_00000000_00000001; t0.sink.m[ 0] = 64'h00000000_00000000;
    t0.src.m[ 1] = 67'h1_00000001_00000001; t0.sink.m[ 1] = 64'h00000000_00000001;
    t0.src.m[ 2] = 67'h1_ffffffff_ffffffff; t0.sink.m[ 2] = 64'h00000000_00000001;
    t0.src.m[ 3] = 67'h1_00000222_0000002a; t0.sink.m[ 3] = 64'h00000000_0000000d;
    t0.src.m[ 4] = 67'h1_0000002a_fffffffe; t0.sink.m[ 4] = 64'h00000000_ffffffeb;
    t0.src.m[ 5] = 67'h1_ffffff9c_00000019; t0.sink.m[ 5] = 64'h00000000_fffffffc;
    t0.src.m[ 6] = 67'h1_0000007f_fffffffe; t0.sink.m[ 6] = 64'h00000001_ffffffc1;
    t0.src.m[ 7] = 67'h1_80000000_ffffffff; t0.sink.m[ 7] = 64'h00000000_80000000;
    t0.src.m[ 8] = 67'h1_80000001_00000007; t0.sink.m[ 8] = 64'hffffffff_edb6db6e;
    t0.src.m[ 9] = 67'h1_7fffffff_ffffffff; t0.sink.m[ 9] = 64'h00000000_80000001;
    t0.src.m[10] = 67'h1_fffffffe_7fffffff; t0.sink.m[10] = 64'hfffffffe_00000000;
    t0.src.m[11] = 67'h1_00000005_ffffffff; t0.sink.m[11] = 64'h00000000_fffffffb;
    t0.src.m[12] = 67'h1_80000000_00000002; t0.sink.m[12] = 64'h00000000_c0000000;
    t0.src.m[13] = 67'h1_7fffffff_00000005; t0.sink.m[13] = 64'h00000002_19999999;
    t0.src.m[14] = 67'h1_12345678_00001000; t0.sink.m[14] = 64'h00000678_00012345;
    t0.src.m[15] = 67'h1_fffffffd_00000007; t0.sink.m[15] = 64'hfffffffd_00000000;
    t0.src.m[16] = 67'h1_deadbeef_0000beef; t0.sink.m[16] = 64'hffffda72_ffffd353;
    t0.src.m[17] = 67'h1_40000000_00000010; t0.sink.m[17] = 64'h00000000_04000000;
    t0.src.m[18] = 67'h1_ffffffff_7fffffff; t0.sink.m[18] = 64'hffffffff_00000000;
    t0.src.m[19] = 67'h1_00000002_80000000; t0.sink.m[19] = 64'h00000002_00000000;
    

    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #200000; `VC_TEST_CHECK( "Is sink finished?", t0_done )
  end
  `VC_TEST_CASE_END
  
  // ---------------------------------------------------------------------
  // Case 3: divu/remu (UNSIGNED, packed as {remainder, quotient})
  // func = 2
  // ---------------------------------------------------------------------

  `VC_TEST_CASE_BEGIN( 3, "divu/remu (unsigned, packed)" )
  `VC_TEST_CASE_INIT(67, 64)
  begin
    t0.src.m[ 0] = 67'h2_00000000_00000001; t0.sink.m[ 0] = 64'h00000000_00000000;
    t0.src.m[ 1] = 67'h2_00000001_00000001; t0.sink.m[ 1] = 64'h00000000_00000001;
    t0.src.m[ 2] = 67'h2_00000032_00000222; t0.sink.m[ 2] = 64'h00000032_00000000;
    t0.src.m[ 3] = 67'h2_00000222_00000032; t0.sink.m[ 3] = 64'h0000002e_0000000a;
    t0.src.m[ 4] = 67'h2_0a01b044_0000b14a; t0.sink.m[ 4] = 64'h00000006_00000e73;
    t0.src.m[ 5] = 67'h2_deadbeef_0000beef; t0.sink.m[ 5] = 64'h0000227f_00012a90;
    t0.src.m[ 6] = 67'h2_f5fe4fbc_00004eb6; t0.sink.m[ 6] = 64'h000006f0_00032012;
    t0.src.m[ 7] = 67'h2_ffffffff_80000000; t0.sink.m[ 7] = 64'h7fffffff_00000001;
    t0.src.m[ 8] = 67'h2_ffffffff_00000002; t0.sink.m[ 8] = 64'h00000001_7fffffff;
    t0.src.m[ 9] = 67'h2_80000000_00000002; t0.sink.m[ 9] = 64'h00000000_40000000;
    t0.src.m[10] = 67'h2_7fffffff_00000002; t0.sink.m[10] = 64'h00000001_3fffffff;
    t0.src.m[11] = 67'h2_80000000_7fffffff; t0.sink.m[11] = 64'h00000001_00000001;
    t0.src.m[12] = 67'h2_12345678_9abcdef0; t0.sink.m[12] = 64'h12345678_00000000;
    t0.src.m[13] = 67'h2_fffffffe_0000ffff; t0.sink.m[13] = 64'h0000fffe_00010000;
    t0.src.m[14] = 67'h2_00ff00ff_000000ff; t0.sink.m[14] = 64'h00000000_00010001;
    t0.src.m[15] = 67'h2_40000000_00000010; t0.sink.m[15] = 64'h00000000_04000000;
    t0.src.m[16] = 67'h2_ffffffff_ffffffff; t0.sink.m[16] = 64'h00000000_00000001;
    t0.src.m[17] = 67'h2_00010000_00000003; t0.sink.m[17] = 64'h00000001_00005555;
    t0.src.m[18] = 67'h2_80000001_00007fff; t0.sink.m[18] = 64'h00000003_00010002;
    t0.src.m[19] = 67'h2_7fffffff_7ffffffe; t0.sink.m[19] = 64'h00000001_00000001;

    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #200000; `VC_TEST_CHECK( "Is sink finished?", t0_done )
  end
  `VC_TEST_CASE_END

  // ---------------------------------------------------------------------
  // Case 4: MIXED (mul / signed div-rem / unsigned divu-remu)
  // func: 0=mul, 1=div/rem (signed), 2=divu/remu (unsigned)
  // ---------------------------------------------------------------------

  `VC_TEST_CASE_BEGIN( 4, "mixed" )
  `VC_TEST_CASE_INIT(67, 64)
  begin
    t0.src.m[ 0] = 67'h0_00000002_00000003; t0.sink.m[ 0] = 64'h00000000_00000006;
    t0.src.m[ 1] = 67'h1_fffffff9_00000002; t0.sink.m[ 1] = 64'hffffffff_fffffffd;
    t0.src.m[ 2] = 67'h2_ffffffff_80000000; t0.sink.m[ 2] = 64'h7fffffff_00000001;
    t0.src.m[ 3] = 67'h1_80000000_ffffffff; t0.sink.m[ 3] = 64'h00000000_80000000;
    t0.src.m[ 4] = 67'h0_ffffffff_00000005; t0.sink.m[ 4] = 64'hffffffff_fffffffb;
    t0.src.m[ 5] = 67'h2_0000000f_00000010; t0.sink.m[ 5] = 64'h0000000f_00000000;
    t0.src.m[ 6] = 67'h1_ffffffff_00000002; t0.sink.m[ 6] = 64'hffffffff_00000000;
    t0.src.m[ 7] = 67'h0_00010000_00010000; t0.sink.m[ 7] = 64'h00000001_00000000;
    t0.src.m[ 8] = 67'h1_12345678_00001000; t0.sink.m[ 8] = 64'h00000678_00012345;
    t0.src.m[ 9] = 67'h2_80000000_7fffffff; t0.sink.m[ 9] = 64'h00000001_00000001;
    t0.src.m[10] = 67'h0_fffffffe_7fffffff; t0.sink.m[10] = 64'hffffffff_00000002;
    t0.src.m[11] = 67'h2_40000000_00000010; t0.sink.m[11] = 64'h00000000_04000000;
    t0.src.m[12] = 67'h1_00000005_fffffffe; t0.sink.m[12] = 64'h00000001_fffffffe;
    t0.src.m[13] = 67'h2_ffffffff_00000002; t0.sink.m[13] = 64'h00000001_7fffffff;
    t0.src.m[14] = 67'h0_7fffffff_00000002; t0.sink.m[14] = 64'h00000000_fffffffe;
    t0.src.m[15] = 67'h2_00000002_80000000; t0.sink.m[15] = 64'h00000002_00000000;


    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #200000; `VC_TEST_CHECK( "Is sink finished?", t0_done )
  end
  `VC_TEST_CASE_END

  `VC_TEST_SUITE_END( 4 )

endmodule
