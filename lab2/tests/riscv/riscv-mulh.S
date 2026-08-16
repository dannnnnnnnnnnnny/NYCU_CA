//========================================================================
// riscv-mulh.S
//========================================================================

#include "riscv-macros.h"

	TEST_RISCV_BEGIN

	//--------------------------------------------------------------------
	// Arithmetic tests
	//--------------------------------------------------------------------

	// Zero and one operands

	TEST_RR_OP( mulh,  0, 0, 0 )
	TEST_RR_OP( mulh,  1, 0, 0 )
	TEST_RR_OP( mulh,  0, 1, 0 )
	TEST_RR_OP( mulh,  1, 1, 0 )
	TEST_RR_OP( mulh, -1, 1, -1 )
	TEST_RR_OP( mulh, -1, -1, 0 )
	TEST_RR_OP( mulh, 0x00010000, 0x00010000, 1 )
	TEST_RR_OP( mulh, 0x7fffffff, 0x7fffffff, 0x3fffffff )
	TEST_RR_OP( mulh, 0x80000000, 0x80000000, 0x40000000 )
	TEST_RR_OP( mulh, -123456789, 987654321, -28389653 )
	TEST_RR_OP( mulh, -123456789, -987654321, 28389652 )
	TEST_RR_OP( mulh, 0x12345678, 0x87654321, -143886707 )
	// Corner cases exercising sign extension and saturation of high bits
	TEST_RR_OP( mulh, 0x80000000, 0x7fffffff, 0xc0000000 )
	TEST_RR_OP( mulh, 0x80000000, 0x00000002, 0xffffffff )
	TEST_RR_OP( mulh, 0xffffffff, 0x70000000, 0xffffffff )
	TEST_RR_OP( mulh, 0x40000000, 0x40000000, 0x10000000 )

	//--------------------------------------------------------------------
	// Source/Destination tests
	//--------------------------------------------------------------------

	TEST_RR_SRC0_EQ_DEST( mulh, 0x00010000, 0x00020000, 2 )
	TEST_RR_SRC1_EQ_DEST( mulh, 0x00020000, 0x00010000, 2 )
	TEST_RR_SRC0_EQ_SRC1( mulh, 0x80000000, 0x40000000 )
	TEST_RR_SRCS_EQ_DEST( mulh, 0xffff0000, 1 )

	//--------------------------------------------------------------------
	// Bypassing tests
	//--------------------------------------------------------------------

	TEST_RR_DEST_BYP( 0, mulh, 0x80000000, 0x80000000, 0x40000000 )
	TEST_RR_DEST_BYP( 1, mulh, -123456789, 987654321, -28389653 )
	TEST_RR_DEST_BYP( 2, mulh, 0x7fffffff, 0x7fffffff, 0x3fffffff )

	TEST_RR_SRC01_BYP( 0, 0, mulh, 0x00010000, 0x00010000, 1 )
	TEST_RR_SRC01_BYP( 0, 1, mulh, -1, 0x7fffffff, -1 )
	TEST_RR_SRC01_BYP( 1, 0, mulh, -1, 0x80000000, 0 )

	TEST_RR_SRC10_BYP( 0, 0, mulh, 0x00010000, 0x00020000, 2 )
	TEST_RR_SRC10_BYP( 0, 1, mulh, 0xffff0000, 0x00010000, -1 )
	TEST_RR_SRC10_BYP( 1, 0, mulh, 0x12345678, 0x87654321, -143886707 )

	TEST_RISCV_END
