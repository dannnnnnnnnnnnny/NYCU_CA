//========================================================================
// Test for Muldiv Unit
//========================================================================

`include "imuldiv-MulDivReqMsg.v"
`include "imuldiv-IntMulIterative.v"
`include "vc-TestRandDelaySource.v"
`include "vc-TestRandDelaySink.v"
`include "vc-Test.v"

//------------------------------------------------------------------------
// Helper Module
//------------------------------------------------------------------------

module imuldiv_IntMulIterative_helper
(
  input       clk,
  input       reset,
  output      done
);

  wire [66:0] src_msg;
  wire  [2:0] src_msg_func;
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

  vc_TestRandDelaySource#(67,1024,3) src
  (
    .clk   (clk),
    .reset (reset),
    .msg   (src_msg),
    .val   (src_val),
    .rdy   (src_rdy),
    .done  (src_done)
  );

  imuldiv_MulDivReqMsgFromBits msgfrombits
  (
    .bits (src_msg),
    .func (src_msg_func),
    .a    (src_msg_a),
    .b    (src_msg_b)
  );

  imuldiv_IntMulIterative imul
  (
    .clk                (clk),
    .reset              (reset),
    .mulreq_msg_fn      (src_msg_func),
    .mulreq_msg_a       (src_msg_a),
    .mulreq_msg_b       (src_msg_b),
    .mulreq_val         (src_val),
    .mulreq_rdy         (src_rdy),
    .mulresp_msg_result (sink_msg),
    .mulresp_val        (sink_val),
    .mulresp_rdy        (sink_rdy)
  );

  vc_TestRandDelaySink#(64,1024,3) sink
  (
    .clk   (clk),
    .reset (reset),
    .msg   (sink_msg),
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
  //initial begin
  //  $dumpfile("dump.vcd");
  //  $dumpvars;
  //end

  `VC_TEST_SUITE_BEGIN( "imuldiv-IntMulIterative" )

  reg  t0_reset = 1'b1;
  wire t0_done;

  imuldiv_IntMulIterative_helper t0
  (
    .clk   (clk),
    .reset (t0_reset),
    .done  (t0_done)
  );

  `VC_TEST_CASE_BEGIN( 1, "mul" )
  begin

    t0.src.src.m[0] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'h00000000, 32'h00000000 }; t0.sink.sink.m[0] = 64'h00000000_00000000;
    t0.src.src.m[1] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'h00000001, 32'h00000001 }; t0.sink.sink.m[1] = 64'h00000000_00000001;
    t0.src.src.m[2] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'hffffffff, 32'h00000001 }; t0.sink.sink.m[2] = 64'hffffffff_ffffffff;
    t0.src.src.m[3] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'h00000001, 32'hffffffff }; t0.sink.sink.m[3] = 64'hffffffff_ffffffff;
    t0.src.src.m[4] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'hffffffff, 32'hffffffff }; t0.sink.sink.m[4] = 64'h00000000_00000001;
    t0.src.src.m[5] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'h00000008, 32'h00000003 }; t0.sink.sink.m[5] = 64'h00000000_00000018;
    t0.src.src.m[6] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'hfffffff8, 32'h00000008 }; t0.sink.sink.m[6] = 64'hffffffff_ffffffc0;
    t0.src.src.m[7] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'hfffffff8, 32'hfffffff8 }; t0.sink.sink.m[7] = 64'h00000000_00000040;
    t0.src.src.m[8] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'h0deadbee, 32'h10000000 }; t0.sink.sink.m[8] = 64'h00deadbe_e0000000;
    t0.src.src.m[9] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MUL,  32'hdeadbeef, 32'h10000000 }; t0.sink.sink.m[9] = 64'hfdeadbee_f0000000;

    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #10000; `VC_TEST_CHECK( "Is sink finished?", t0_done )

  end
  `VC_TEST_CASE_END

  `VC_TEST_CASE_BEGIN( 2, "mulh" )
  begin

    t0.src.src.m[0] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'h7fffffff, 32'h7fffffff };
    t0.src.src.m[1] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'h80000000, 32'h80000000 };
    t0.src.src.m[2] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'h80000000, 32'h00000002 };
    t0.src.src.m[3] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'hfffffff6, 32'h00000008 };
    t0.src.src.m[4] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'h00000000, 32'h12345678 };
    t0.src.src.m[5] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'hffffffff, 32'hffffffff };
    t0.src.src.m[6] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'h7fffffff, 32'hffffffff };
    t0.src.src.m[7] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'h0000ffff, 32'h0000ffff };
    t0.src.src.m[8] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'hdeadbeef, 32'h10000000 };
    t0.src.src.m[9] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULH, 32'h80000000, 32'hffffffff };

    t0.sink.sink.m[0] = 64'h3fffffff_00000001;
    t0.sink.sink.m[1] = 64'h40000000_00000000;
    t0.sink.sink.m[2] = 64'hffffffff_00000000;
    t0.sink.sink.m[3] = 64'hffffffff_ffffffb0;
    t0.sink.sink.m[4] = 64'h00000000_00000000;
    t0.sink.sink.m[5] = 64'h00000000_00000001;
    t0.sink.sink.m[6] = 64'hffffffff_80000001;
    t0.sink.sink.m[7] = 64'h00000000_fffe0001;
    t0.sink.sink.m[8] = 64'hfdeadbee_f0000000;
    t0.sink.sink.m[9] = 64'h00000000_80000000;

    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #10000; `VC_TEST_CHECK( "Is sink finished?", t0_done )

  end
  `VC_TEST_CASE_END

  `VC_TEST_CASE_BEGIN( 3, "mulhu" )
  begin

    t0.src.src.m[0] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'hffffffff, 32'hffffffff };
    t0.src.src.m[1] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'hffffffff, 32'h80000000 };
    t0.src.src.m[2] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'h80000000, 32'h80000000 };
    t0.src.src.m[3] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'hffffffff, 32'h00000002 };
    t0.src.src.m[4] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'h00000000, 32'hffffffff };
    t0.src.src.m[5] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'h12345678, 32'h9abcdef0 };
    t0.src.src.m[6] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'h0fffffff, 32'hf000000f };
    t0.src.src.m[7] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'h7fffffff, 32'hffffffff };
    t0.src.src.m[8] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'hdeadbeef, 32'h0000ffff };
    t0.src.src.m[9] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHU, 32'hffffffff, 32'h00000000 };

    t0.sink.sink.m[0] = 64'hfffffffe_00000001;
    t0.sink.sink.m[1] = 64'h7fffffff_80000000;
    t0.sink.sink.m[2] = 64'h40000000_00000000;
    t0.sink.sink.m[3] = 64'h00000001_fffffffe;
    t0.sink.sink.m[4] = 64'h00000000_00000000;
    t0.sink.sink.m[5] = 64'h0b00ea4e_242d2080;
    t0.sink.sink.m[6] = 64'h0effffff_fffffff1;
    t0.sink.sink.m[7] = 64'h7ffffffe_80000001;
    t0.sink.sink.m[8] = 64'h0000deac_e0414111;
    t0.sink.sink.m[9] = 64'h00000000_00000000;

    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #10000; `VC_TEST_CHECK( "Is sink finished?", t0_done )

  end
  `VC_TEST_CASE_END

  `VC_TEST_CASE_BEGIN( 4, "mulhsu" )
  begin

    t0.src.src.m[0] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'hffffffff, 32'hffffffff };
    t0.src.src.m[1] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'h80000000, 32'h00000002 };
    t0.src.src.m[2] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'h7fffffff, 32'hffffffff };
    t0.src.src.m[3] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'hfffffff6, 32'h00000008 };
    t0.src.src.m[4] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'h00000000, 32'hffffffff };
    t0.src.src.m[5] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'hffffffff, 32'h00000002 };
    t0.src.src.m[6] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'h80000000, 32'hffffffff };
    t0.src.src.m[7] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'h7fffffff, 32'h12345678 };
    t0.src.src.m[8] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'h80000000, 32'h12345678 };
    t0.src.src.m[9] = { `IMULDIV_MULDIVREQ_MSG_FUNC_MULHSU, 32'hffffffff, 32'h80000000 };

    t0.sink.sink.m[0] = 64'hffffffff_00000001;
    t0.sink.sink.m[1] = 64'hffffffff_00000000;
    t0.sink.sink.m[2] = 64'h7ffffffe_80000001;
    t0.sink.sink.m[3] = 64'hffffffff_ffffffb0;
    t0.sink.sink.m[4] = 64'h00000000_00000000;
    t0.sink.sink.m[5] = 64'hffffffff_fffffffe;
    t0.sink.sink.m[6] = 64'h80000000_80000000;
    t0.sink.sink.m[7] = 64'h091a2b3b_edcba988;
    t0.sink.sink.m[8] = 64'hf6e5d4c4_00000000;
    t0.sink.sink.m[9] = 64'hffffffff_80000000;

    #5;   t0_reset = 1'b1;
    #20;  t0_reset = 1'b0;
    #10000; `VC_TEST_CHECK( "Is sink finished?", t0_done )

  end
  `VC_TEST_CASE_END

  `VC_TEST_SUITE_END( 4 )

endmodule
