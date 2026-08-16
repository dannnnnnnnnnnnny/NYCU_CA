//========================================================================
// riscv-mulhu.S
//========================================================================

#include "riscv-macros.h"

	TEST_RISCV_BEGIN

	//--------------------------------------------------------------------
	// Arithmetic tests
	//--------------------------------------------------------------------

	// Zero and one operands

	TEST_RR_OP( mulhu, 0x00000000, 0x00000000, 0x00000000 )
	TEST_RR_OP( mulhu, 0x00000000, 0x00000001, 0x00000000 )
	TEST_RR_OP( mulhu, 0x00000001, 0x00000000, 0x00000000 )
	TEST_RR_OP( mulhu, 0x00000001, 0x00000001, 0x00000000 )

	// General arithmetic cases

	TEST_RR_OP( mulhu, 0xffffffff, 0xffffffff, 0xfffffffe )
	TEST_RR_OP( mulhu, 0x80000000, 0x80000000, 0x40000000 )
	TEST_RR_OP( mulhu, 0x00010000, 0x00010000, 0x00000001 )
	TEST_RR_OP( mulhu, 0x12345678, 0x87654321, 0x09a0cd05 )
	TEST_RR_OP( mulhu, 0xffffffff, 0x00000002, 0x00000001 )
	TEST_RR_OP( mulhu, 0x00000002, 0xffffffff, 0x00000001 )
	TEST_RR_OP( mulhu, 0xabcdef12, 0x12345678, 0x0c379aab )
	TEST_RR_OP( mulhu, 0x0fedcba9, 0x76543210, 0x075cd904 )
	// Corner cases that maximize carries into the high word
	TEST_RR_OP( mulhu, 0xffffffff, 0x80000000, 0x7fffffff )
	TEST_RR_OP( mulhu, 0xffffffff, 0xfffffffe, 0xfffffffd )
	TEST_RR_OP( mulhu, 0xfffffffe, 0xfffffffd, 0xfffffffb )
	TEST_RR_OP( mulhu, 0x00000003, 0x80000000, 0x00000001 )
	TEST_RR_OP( mulhu, 0xf0000000, 0xf0000000, 0xe1000000 )

	//--------------------------------------------------------------------
	// Source/Destination tests
	//--------------------------------------------------------------------

	TEST_RR_SRC0_EQ_DEST( mulhu, 0xffff0000, 0x00010000, 0x0000ffff )
	TEST_RR_SRC1_EQ_DEST( mulhu, 0x00010000, 0xffff0000, 0x0000ffff )
	TEST_RR_SRC0_EQ_SRC1( mulhu, 0x80000000, 0x40000000 )
	TEST_RR_SRCS_EQ_DEST( mulhu, 0xffffffff, 0xfffffffe )

	//--------------------------------------------------------------------
	// Bypassing tests
	//--------------------------------------------------------------------

	TEST_RR_DEST_BYP( 0, mulhu, 0x12345678, 0x87654321, 0x09a0cd05 )
	TEST_RR_DEST_BYP( 1, mulhu, 0xabcdef12, 0x12345678, 0x0c379aab )
	TEST_RR_DEST_BYP( 2, mulhu, 0x0fedcba9, 0x76543210, 0x075cd904 )

	TEST_RR_SRC01_BYP( 0, 0, mulhu, 0xffffffff, 0xffffffff, 0xfffffffe )
	TEST_RR_SRC01_BYP( 0, 1, mulhu, 0x80000000, 0x80000000, 0x40000000 )
	TEST_RR_SRC01_BYP( 1, 0, mulhu, 0x00010000, 0x00010000, 0x00000001 )

	TEST_RR_SRC10_BYP( 0, 0, mulhu, 0xffffffff, 0x00000002, 0x00000001 )
	TEST_RR_SRC10_BYP( 0, 1, mulhu, 0x00000002, 0xffffffff, 0x00000001 )
	TEST_RR_SRC10_BYP( 1, 0, mulhu, 0xffff0000, 0x00010000, 0x0000ffff )

	TEST_RISCV_END
