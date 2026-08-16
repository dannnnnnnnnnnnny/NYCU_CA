//========================================================================
// riscv-mulhsu.S
//========================================================================

#include "riscv-macros.h"

	TEST_RISCV_BEGIN

	//--------------------------------------------------------------------
	// Arithmetic tests
	//--------------------------------------------------------------------

	TEST_RR_OP( mulhsu,  0,           0,           0 )
	TEST_RR_OP( mulhsu,  1,           0,           0 )
	TEST_RR_OP( mulhsu,  0,           1,           0 )
	TEST_RR_OP( mulhsu,  1,           1,           0 )
	TEST_RR_OP( mulhsu, -1,           1,          -1 )
	TEST_RR_OP( mulhsu, -1,  0xffffffff,          -1 )
	TEST_RR_OP( mulhsu,  0x00010000, 0x00010000,  1 )
	TEST_RR_OP( mulhsu,  0x7fffffff, 0xffffffff,  2147483646 )
	TEST_RR_OP( mulhsu, -0x80000000, 0xffffffff, -2147483648 )
	TEST_RR_OP( mulhsu, -123456789,  987654321,  -28389653 )
	TEST_RR_OP( mulhsu,  0x12345678, 0x87654321,  161533189 )
	// Corner cases mixing signed and unsigned extremes
	TEST_RR_OP( mulhsu,  0x80000000, 0x00000002, -1 )
	TEST_RR_OP( mulhsu,  0x80000001, 0xffffffff,  0x80000001 )
	TEST_RR_OP( mulhsu, -1,           0x80000000, -1 )
	TEST_RR_OP( mulhsu,  0xc0000000,  0x80000000,  0xe0000000 )
	TEST_RR_OP( mulhsu,  0x7fffffff,  0x80000000,  0x3fffffff )

	//--------------------------------------------------------------------
	// Source/Destination tests
	//--------------------------------------------------------------------

	TEST_RR_SRC0_EQ_DEST( mulhsu, 0x00010000, 0x00020000, 2 )
	TEST_RR_SRC1_EQ_DEST( mulhsu, 0x00020000, 0x00010000, 2 )
	TEST_RR_SRC0_EQ_SRC1( mulhsu, 0x80000000, 0xC0000000 )
	TEST_RR_SRCS_EQ_DEST( mulhsu, 0xffff0000, 0xffff0001 )

	//--------------------------------------------------------------------
	// Bypassing tests
	//--------------------------------------------------------------------

	TEST_RR_DEST_BYP( 0, mulhsu, 0x80000000, 0x80000000, 0xC0000000 )
	TEST_RR_DEST_BYP( 1, mulhsu, -123456789, 987654321, -28389653 )
	TEST_RR_DEST_BYP( 2, mulhsu, 0x7fffffff, 0x7fffffff, 0x3fffffff )

	TEST_RR_SRC01_BYP( 0, 0, mulhsu, 0x00010000, 0x00010000, 1 )
	TEST_RR_SRC01_BYP( 0, 1, mulhsu, -1,           0x7fffffff, -1 )
	TEST_RR_SRC01_BYP( 1, 0, mulhsu, -1,           0x80000000, -1 )

	TEST_RR_SRC10_BYP( 0, 0, mulhsu, 0x00010000, 0x00020000, 2 )
	TEST_RR_SRC10_BYP( 0, 1, mulhsu, 0xffff0000, 0x00010000, -1 )
	TEST_RR_SRC10_BYP( 1, 0, mulhsu, 0x12345678, 0x87654321, 161533189 )

	TEST_RISCV_END
