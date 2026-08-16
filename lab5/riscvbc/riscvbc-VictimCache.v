//====================================================================================
// Victim Cache Design
//====================================================================================

`ifndef RISCV_VICTIM_CACHE_V
`define RISCV_VICTIM_CACHE_V

`include "riscvbc-CacheMsg.v"
`include "vc-RAMs.v"

module riscv_VictimCache (
    input                  clk,
    input                  reset,

    // 查詢：帶入欲比對的 block tag（addr[31:6]），lookup_en=1 時輸出命中
    input                  lookup_en,
    input  [`VC_TAG_BITS-1:0] lookup_tag,
    output                 lookup_hit,
    output [`BLK_SIZE-1:0] lookup_data,
    output                 lookup_dirty,
    output [`VC_TAG_BITS-1:0] lookup_tag_out,

    // pop_hit=1 時，命中 entry 會被清空（搬回主 cache）
    input                  pop_hit,

    // 插入：把從主 cache 驅逐出的 block 放入 VC
    input                  insert_en,
    input  [`VC_TAG_BITS-1:0] insert_tag,
    input  [`BLK_SIZE-1:0] insert_data,
    input                  insert_dirty,

    // 當 VC 也需要驅逐時的資訊（寫回主記憶體用）
    output                 evict_valid,
    output [`VC_TAG_BITS-1:0] evict_tag,
    output [`BLK_SIZE-1:0] evict_data,
    output                 evict_dirty,
    output                 evict_way   // 0->entry0, 1->entry1
);

// Victim cache：2-entry fully-associative
localparam VC_ENTRIES     = 2;
localparam VC_TAG_BITS    = `VC_TAG_BITS;       // block addr: [31:6]
localparam VC_TAG_ENTRY   = `VC_TAG_ENTRY_BITS; // {tag, valid, dirty}

//--------------------------------------------------------------------------
// Storage (two single-entry RAMs per way, with reset)
//--------------------------------------------------------------------------

wire                    tag0_wen, tag1_wen;
wire [VC_TAG_ENTRY-1:0] tag0_wdata, tag1_wdata;
wire                    data0_wen, data1_wen;
wire [`BLK_SIZE-1:0]    data0_wdata, data1_wdata;

wire [VC_TAG_ENTRY-1:0] tag_entry0_q;
wire [VC_TAG_ENTRY-1:0] tag_entry1_q;
wire [`BLK_SIZE-1:0]    data_entry0_q;
wire [`BLK_SIZE-1:0]    data_entry1_q;

vc_RAM_rst_1w1r_pf #(
    .DATA_SZ     (`BLK_SIZE),
    .ENTRIES     (1),
    .ADDR_SZ     (1),
    .RESET_VALUE (0)
) vc_data_way0 (
    .clk     (clk),
    .reset_p (reset),
    .raddr   (1'b0),
    .rdata   (data_entry0_q),
    .wen_p   (data0_wen),
    .waddr_p (1'b0),
    .wdata_p (data0_wdata)
);

vc_RAM_rst_1w1r_pf #(
    .DATA_SZ     (`BLK_SIZE),
    .ENTRIES     (1),
    .ADDR_SZ     (1),
    .RESET_VALUE (0)
) vc_data_way1 (
    .clk     (clk),
    .reset_p (reset),
    .raddr   (1'b0),
    .rdata   (data_entry1_q),
    .wen_p   (data1_wen),
    .waddr_p (1'b0),
    .wdata_p (data1_wdata)
);

vc_RAM_rst_1w1r_pf #(
    .DATA_SZ     (VC_TAG_ENTRY),
    .ENTRIES     (1),
    .ADDR_SZ     (1),
    .RESET_VALUE (0)
) vc_tag_way0 (
    .clk     (clk),
    .reset_p (reset),
    .raddr   (1'b0),
    .rdata   (tag_entry0_q),
    .wen_p   (tag0_wen),
    .waddr_p (1'b0),
    .wdata_p (tag0_wdata)
);

vc_RAM_rst_1w1r_pf #(
    .DATA_SZ     (VC_TAG_ENTRY),
    .ENTRIES     (1),
    .ADDR_SZ     (1),
    .RESET_VALUE (0)
) vc_tag_way1 (
    .clk     (clk),
    .reset_p (reset),
    .raddr   (1'b0),
    .rdata   (tag_entry1_q),
    .wen_p   (tag1_wen),
    .waddr_p (1'b0),
    .wdata_p (tag1_wdata)
);

//--------------------------------------------------------------------------
// Decode tag entries
//--------------------------------------------------------------------------

wire [VC_TAG_BITS-1:0] tag0   = tag_entry0_q[VC_TAG_ENTRY-1:2];
wire                   valid0 = tag_entry0_q[1];
wire                   dirty0 = tag_entry0_q[0];

wire [VC_TAG_BITS-1:0] tag1   = tag_entry1_q[VC_TAG_ENTRY-1:2];
wire                   valid1 = tag_entry1_q[1];
wire                   dirty1 = tag_entry1_q[0];

//--------------------------------------------------------------------------
// Lookup
//--------------------------------------------------------------------------

wire hit0 = lookup_en && valid0 && (lookup_tag == tag0);
wire hit1 = lookup_en && valid1 && (lookup_tag == tag1);
wire hit  = hit0 || hit1;

wire hit_way = hit1;  // 若兩者同時命中（理論不會），優先 way1

assign lookup_hit     = hit;
assign lookup_data    = hit1 ? data_entry1_q : data_entry0_q;
assign lookup_dirty   = hit1 ? dirty1        : dirty0;
assign lookup_tag_out = hit1 ? tag1          : tag0;

//--------------------------------------------------------------------------
// Replacement / eviction policy (LRU)
//--------------------------------------------------------------------------

// lru=0 → 下次滿的時候踢掉 way0；lru=1 → 踢掉 way1
reg lru;

// 選擇插入目標 entry
wire target_way = (hit && pop_hit) ? hit_way :
                  (~valid0)        ? 1'b0    :
                  (~valid1)        ? 1'b1    :
                  lru;

//--------------------------------------------------------------------------
// Evict info（當插入覆蓋一個有效 entry 時觸發）
//--------------------------------------------------------------------------

wire                 target_valid = target_way ? valid1 : valid0;
wire                 target_dirty = target_way ? dirty1 : dirty0;
wire [VC_TAG_BITS-1:0] target_tag  = target_way ? tag1 : tag0;
wire [`BLK_SIZE-1:0]   target_data = target_way ? data_entry1_q : data_entry0_q;

assign evict_valid = insert_en && target_valid && ~(hit && pop_hit && (target_way == hit_way));
assign evict_dirty = evict_valid ? target_dirty : 1'b0;
assign evict_tag   = evict_valid ? target_tag   : {VC_TAG_BITS{1'b0}};
assign evict_data  = evict_valid ? target_data  : {`BLK_SIZE{1'b0}};
assign evict_way   = target_way;

//--------------------------------------------------------------------------
// Write enables/data for each way
//--------------------------------------------------------------------------

wire clear0     = hit0 && pop_hit;
wire clear1     = hit1 && pop_hit;
wire do_insert0 = insert_en && (target_way == 1'b0);
wire do_insert1 = insert_en && (target_way == 1'b1);

assign tag0_wen  = clear0 | do_insert0;
assign tag1_wen  = clear1 | do_insert1;
assign data0_wen = clear0 | do_insert0;
assign data1_wen = clear1 | do_insert1;

assign tag0_wdata  = do_insert0 ? { insert_tag, 1'b1, insert_dirty }
                                 : {VC_TAG_ENTRY{1'b0}}; // clear
assign tag1_wdata  = do_insert1 ? { insert_tag, 1'b1, insert_dirty }
                                 : {VC_TAG_ENTRY{1'b0}};

assign data0_wdata = do_insert0 ? insert_data : {`BLK_SIZE{1'b0}};
assign data1_wdata = do_insert1 ? insert_data : {`BLK_SIZE{1'b0}};

//--------------------------------------------------------------------------
// LRU update
//--------------------------------------------------------------------------

always @(posedge clk) begin
    if (reset)
        lru <= 1'b0;
    else if (hit)
        lru <= ~hit_way;    // 命中 → 另一個成為 LRU
    else if (insert_en)
        lru <= ~target_way; // 新插入 → 另一個成為 LRU
end

endmodule

`endif  /* RISCV_VICTIM_CACHE_V */
