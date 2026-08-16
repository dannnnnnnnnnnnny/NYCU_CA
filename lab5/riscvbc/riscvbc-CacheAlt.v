//====================================================================================
// Cache Alt Design with Victim Cache Integration
//====================================================================================

`ifndef RISCV_CACHE_ALT_V
`define RISCV_CACHE_ALT_V

`include "riscvbc-CacheMsg.v"
`include "vc-RAMs.v"
`include "riscvbc-VictimCache.v"

module riscv_CacheAlt (
    input clk,
    input reset,

    input                                   memreq_val,
    output                                  memreq_rdy,
    input  [`VC_MEM_REQ_MSG_SZ(32,32)-1:0]  memreq_msg,

    output                                  memresp_val,
    input                                   memresp_rdy,
    output [`VC_MEM_RESP_MSG_SZ(32)-1:0]    memresp_msg,

    output                                  cachereq_val,
    input                                   cachereq_rdy,
    output [`VC_MEM_REQ_MSG_SZ(32,32)-1:0]  cachereq_msg,

    input                                   cacheresp_val,
    output                                  cacheresp_rdy,
    input  [`VC_MEM_RESP_MSG_SZ(32)-1:0]    cacheresp_msg
);

    // Dpath <-> Ctrl control signals
    wire        memreq_en;
    wire        tag_wen;
    wire        data_wen;
    wire        write_data_mux_sel; // Select write data source: Hit data (0) or Refill/VC (1)
    wire        miss;
    wire        refill_cnt_en;
    wire        refill_cnt_clr;
    wire        wb_cnt_en;
    wire        wb_cnt_clr;
    wire        hit_way_mux_sel;

    // VC specific control signals
    wire        vc_lookup_en;
    wire        vc_pop_hit;
    wire        vc_insert_en;
    wire        vc_hit_sel;      // Select refill source: Memory (0) or VC (1)
    wire        vc_wb_sel;       // Select WB source: L1 Victim (0) or VC Evict (1)

    // Status signals
    wire [2:0]  state;
    wire        type;
    wire        tag0_match;
    wire        tag1_match;
    wire        valid0_bit;
    wire        valid1_bit;
    wire        dirty0_bit;
    wire        dirty1_bit;
    wire        victim_way;
    wire [3:0]  refill_counter;
    wire [3:0]  wb_counter;

    // VC Status signals to Ctrl
    wire        vc_hit;
    wire        vc_evict_valid;
    wire        vc_evict_dirty;

    // VC Interconnect wires (Dpath <-> VC Module)
    wire [`VC_TAG_BITS-1:0] vc_lookup_tag;
    wire [`BLK_SIZE-1:0] vc_lookup_data;
    wire                vc_lookup_dirty;
    wire [`VC_TAG_BITS-1:0] vc_lookup_tag_out; // Tag from VC hit entry

    wire [`VC_TAG_BITS-1:0] vc_insert_tag;
    wire [`BLK_SIZE-1:0] vc_insert_data;
    wire                vc_insert_dirty;

    wire [`VC_TAG_BITS-1:0] vc_evict_tag;
    wire [`BLK_SIZE-1:0] vc_evict_data;
    wire                vc_evict_way;


    //----------------------------------------------------------------------
    // Datapath Instance
    //----------------------------------------------------------------------
    riscv_CacheAltDpath dpath (
        .clk                (clk),
        .reset              (reset),
        
        .memreq_msg         (memreq_msg),
        .cacheresp_msg      (cacheresp_msg),
        .memresp_msg        (memresp_msg),
        .cachereq_msg       (cachereq_msg),
        
        // Control Inputs
        .state              (state),
        .memreq_en          (memreq_en),
        .tag_wen            (tag_wen),
        .data_wen           (data_wen),
        .write_data_mux_sel (write_data_mux_sel),
        .miss               (miss),
        .refill_cnt_en      (refill_cnt_en),
        .refill_cnt_clr     (refill_cnt_clr),
        .wb_cnt_en          (wb_cnt_en),
        .wb_cnt_clr         (wb_cnt_clr),
        .hit_way_mux_sel    (hit_way_mux_sel),
        .vc_hit_sel         (vc_hit_sel),     // VC refill select
        .vc_wb_sel          (vc_wb_sel),      // VC writeback select

        // Status Outputs
        .type               (type),
        .tag0_match         (tag0_match), 
        .tag1_match         (tag1_match),           
        .valid0_bit         (valid0_bit),
        .valid1_bit         (valid1_bit),    
        .dirty0_bit         (dirty0_bit),
        .dirty1_bit         (dirty1_bit),    
        .victim_way         (victim_way),   
        .refill_counter     (refill_counter),    
        .wb_counter         (wb_counter),

        // VC Data Interface
        .vc_lookup_tag      (vc_lookup_tag),
        .vc_lookup_data     (vc_lookup_data),
        .vc_lookup_dirty    (vc_lookup_dirty),
        .vc_insert_tag      (vc_insert_tag),
        .vc_insert_data     (vc_insert_data),
        .vc_insert_dirty    (vc_insert_dirty),
        .vc_evict_tag       (vc_evict_tag),
        .vc_evict_data      (vc_evict_data),
        .vc_evict_valid     (vc_evict_valid)
    );

    //----------------------------------------------------------------------
    // Control Unit Instance
    //----------------------------------------------------------------------
    riscv_CacheAltCtrl ctrl (
        .clk                (clk),
        .reset              (reset),
            
        .memreq_val         (memreq_val),
        .memreq_rdy         (memreq_rdy),  
        .memresp_val        (memresp_val),
        .memresp_rdy        (memresp_rdy),    
        .cachereq_val       (cachereq_val),
        .cachereq_rdy       (cachereq_rdy),
        .cacheresp_val      (cacheresp_val),
        .cacheresp_rdy      (cacheresp_rdy),
              
        // Status Inputs
        .type               (type),
        .tag0_match         (tag0_match), 
        .tag1_match         (tag1_match),           
        .valid0_bit         (valid0_bit),
        .valid1_bit         (valid1_bit),    
        .dirty0_bit         (dirty0_bit),
        .dirty1_bit         (dirty1_bit),    
        .victim_way         (victim_way),            
        .refill_counter     (refill_counter),       
        .wb_counter         (wb_counter),    
        
        // VC Status Inputs
        .vc_hit             (vc_hit),           // VC hit signal
        .vc_evict_valid     (vc_evict_valid),   // VC eviction valid
        .vc_evict_dirty     (vc_evict_dirty),   // VC eviction dirty
        
        // Control Outputs
        .state              (state),
        .memreq_en          (memreq_en),
        .tag_wen            (tag_wen),
        .data_wen           (data_wen), 
        .write_data_mux_sel (write_data_mux_sel),
        .miss               (miss),    
        .refill_cnt_en      (refill_cnt_en),    
        .refill_cnt_clr     (refill_cnt_clr),
        .wb_cnt_en          (wb_cnt_en),
        .wb_cnt_clr         (wb_cnt_clr),       
        .hit_way_mux_sel    (hit_way_mux_sel),
        
        // VC Control Outputs
        .vc_lookup_en       (vc_lookup_en),     // VC lookup enable
        .vc_pop_hit         (vc_pop_hit),       // VC pop hit entry
        .vc_insert_en       (vc_insert_en),     // VC insert enable
        .vc_hit_sel         (vc_hit_sel),       // VC hit mux select
        .vc_wb_sel          (vc_wb_sel)         // VC writeback select
    );

    //----------------------------------------------------------------------
    // Victim Cache Instance
    //----------------------------------------------------------------------
    riscv_VictimCache vc_inst (
        .clk            (clk),
        .reset          (reset),

        // Lookup
        .lookup_en      (vc_lookup_en),
        .lookup_tag     (vc_lookup_tag),
        .lookup_hit     (vc_hit),
        .lookup_data    (vc_lookup_data),
        .lookup_dirty   (vc_lookup_dirty),
        .lookup_tag_out (vc_lookup_tag_out),
        .pop_hit        (vc_pop_hit),

        // Insert (From L1 Victim)
        .insert_en      (vc_insert_en),
        .insert_tag     (vc_insert_tag),
        .insert_data    (vc_insert_data),
        .insert_dirty   (vc_insert_dirty),

        // Evict (To Main Memory WB)
        .evict_valid    (vc_evict_valid),
        .evict_tag      (vc_evict_tag),
        .evict_data     (vc_evict_data),
        .evict_dirty    (vc_evict_dirty),
        .evict_way      (vc_evict_way)
    );

endmodule


//------------------------------------------------------------------------
// Datapath
//------------------------------------------------------------------------

module riscv_CacheAltDpath (
    input         clk,
    input         reset,

    // msg
    input  [`VC_MEM_REQ_MSG_SZ(32,32)-1:0] memreq_msg,
    input    [`VC_MEM_RESP_MSG_SZ(32)-1:0] cacheresp_msg,
    output   [`VC_MEM_RESP_MSG_SZ(32)-1:0] memresp_msg,
    output [`VC_MEM_REQ_MSG_SZ(32,32)-1:0] cachereq_msg,

    // control signal
    input       [2:0]  state,               
    input              memreq_en,           
    input              tag_wen,             
    input              data_wen,            
    input              write_data_mux_sel,  
    input              miss,                
    input              refill_cnt_en,       
    input              refill_cnt_clr,      
    input              wb_cnt_en,           
    input              wb_cnt_clr,          
    input              hit_way_mux_sel,     
    
    // [VC Integration] New Control Signals
    input              vc_hit_sel,          // 1 if refilling from VC hit
    input              vc_wb_sel,           // 1 if writing back VC evicted data

    output             type,                
    output             tag0_match,          
    output             tag1_match,          
    output             valid0_bit,          
    output             valid1_bit,          
    output             dirty0_bit,          
    output             dirty1_bit,          
    output             victim_way,          
    output reg [3:0]   refill_counter,      
    output reg [3:0]   wb_counter,

    // [VC Integration] Interface
    output [`VC_TAG_BITS-1:0] vc_lookup_tag,
    input [`BLK_SIZE-1:0] vc_lookup_data,
    input              vc_lookup_dirty,
    output [`VC_TAG_BITS-1:0] vc_insert_tag,
    output [`BLK_SIZE-1:0] vc_insert_data,
    output             vc_insert_dirty,
    input [`VC_TAG_BITS-1:0] vc_evict_tag,
    input [`BLK_SIZE-1:0] vc_evict_data,
    input              vc_evict_valid
);

    //------------------------------------------------------------------------
    // Combinational logic
    //------------------------------------------------------------------------

    // message
    wire        memreq_type = memreq_msg[`VC_MEM_REQ_MSG_TYPE_FIELD(32,32)];            
    wire [31:0] memreq_addr = memreq_msg[`VC_MEM_REQ_MSG_ADDR_FIELD(32,32)]; 
    wire [1:0]  memreq_len  = memreq_msg[`VC_MEM_REQ_MSG_LEN_FIELD(32,32)];
    wire [31:0] memreq_data = memreq_msg[`VC_MEM_REQ_MSG_DATA_FIELD(32,32)];

    wire [31:0] cacheresp_data = cacheresp_msg[31:0];

    // Latching Request
    reg req_locked;
    always @(posedge clk) begin
      if (reset)              req_locked <= 1'b0;
      else if (memreq_en)     req_locked <= 1'b1;  
      else if (state==IDLE)   req_locked <= 1'b0; // Clear lock in IDLE
    end

    // Muxing Address: Bypass latch in IDLE
    wire use_reg_addr = (state != READ_CACHE) || req_locked;

    // address
    reg [31:0] memreq_addr_reg; 

    wire [31:0]          addr_eff   = use_reg_addr ? memreq_addr_reg : memreq_addr;
    wire [`IDX_BITS-1:0] index_eff  = addr_eff[`OFF_BITS+`IDX_BITS-1:`OFF_BITS];
    wire [`TAG_BITS-1:0] tag_eff    = addr_eff[31:`OFF_BITS+`IDX_BITS];
    wire [`OFF_BITS-1:0] offset_eff = addr_eff[`OFF_BITS-1:0];

    wire [`OFF_BITS-3:0] word_idx = offset_eff[`OFF_BITS-1:2];
    wire [1:0]           byte_off = offset_eff[1:0];

    // [VC Integration] VC Lookup Tag: Use tag from current effective address
    assign vc_lookup_tag = addr_eff[31:6];

    // extract tag and status bits
    wire [46:0] read_tagS;
    wire [22:0] read_tagS0 = read_tagS[22:0];
    wire [22:0] read_tagS1 = read_tagS[45:23];
    wire        LRU_bit    = read_tagS[46];

    // read way0
    wire [`TAG_BITS-1:0] read_tag0  = read_tagS0[22:2];
    assign               valid0_bit = read_tagS0[1];
    assign               dirty0_bit = read_tagS0[0];

    // read way1
    wire [`TAG_BITS-1:0] read_tag1  = read_tagS1[22:2];
    assign               valid1_bit = read_tagS1[1];
    assign               dirty1_bit = read_tagS1[0];

    // Victim Selection: Prefer invalid ways, then LRU
    assign victim_way = (~valid0_bit) ? 1'b0 :    
                        (~valid1_bit) ? 1'b1 :    
                        LRU_bit;                  

    // 2-way data
    wire [`D_SET_SIZE-1:0] read_data;
wire [`BLK_SIZE-1:0] read_data0 = read_data[`BLK_SIZE-1:0];
wire [`BLK_SIZE-1:0] read_data1 = read_data[`D_SET_SIZE-1:`BLK_SIZE];

    // compare tag
    assign tag0_match = ( tag_eff == read_tag0 );
    assign tag1_match = ( tag_eff == read_tag1 );

    // select victim block in main cache (data/tag)
    wire [`BLK_SIZE-1:0] read_data_vc  = ( victim_way ) ? read_data1 : read_data0;
    wire [22:0]          read_tagS_vc  = ( victim_way ) ? read_tagS1 : read_tagS0;

    // select survivor block
    wire [`BLK_SIZE-1:0] read_data_surv = ( victim_way ) ? read_data0 : read_data1;
    wire [22:0]          read_tagS_surv = ( victim_way ) ? read_tagS0 : read_tagS1;

    // registers for latching victim data
    reg [`BLK_SIZE-1:0] read_data_vc_reg;
    reg [22:0]          read_tagS_vc_reg;
    reg [`BLK_SIZE-1:0] read_data_surv_reg;
    reg [22:0]          read_tagS_surv_reg;
    reg                 victim_way_reg;
    reg                 memreq_type_reg; 
    reg [1:0]           memreq_len_reg; 
    reg [31:0]          memreq_data_reg;

    assign type = memreq_type_reg;

    // [VC Integration] VC Insert Data (Use wire signals for immediate insertion)
    assign vc_insert_data = read_data_vc;
    // Reconstruct full address tag for VC: {Tag_from_L1, Index_of_Set}
    assign vc_insert_tag  = { read_tagS_vc[22:2], memreq_addr_reg[`OFF_BITS+`IDX_BITS-1:`OFF_BITS] };
    assign vc_insert_dirty = read_tagS_vc[0]; // Dirty bit

    // select hit block
    wire [`BLK_SIZE-1:0] hit_block_data = ( hit_way_mux_sel ) ? read_data1 : read_data0;

    // read hit
    reg [31:0] read_data_hit;
    always@ (*) begin
        case ( memreq_len_reg )
            2'b01: read_data_hit = hit_block_data[(word_idx*32 + byte_off*8) +: 8]; 
            2'b10: read_data_hit = hit_block_data[(word_idx*32 + byte_off*8) +: 16];
            2'b11: read_data_hit = hit_block_data[(word_idx*32 + byte_off*8) +: 24];
            2'b00: read_data_hit = hit_block_data[(word_idx*32)              +: 32];
        endcase
    end

    // read miss (From Refill Buffer)
    reg [`BLK_SIZE-1:0] refill_data; 
    reg  [31:0]         read_data_miss;
    always@ (*) begin
        case ( memreq_len_reg )
            2'b01: read_data_miss = refill_data[(word_idx*32 + byte_off*8) +: 8];
            2'b10: read_data_miss = refill_data[(word_idx*32 + byte_off*8) +: 16];
            2'b11: read_data_miss = refill_data[(word_idx*32 + byte_off*8) +: 24];
            2'b00: read_data_miss = refill_data[(word_idx*32)              +: 32];
        endcase
    end

    // write hit
    reg [`BLK_SIZE-1:0] write_data_hit;
    always@ (*) begin
        write_data_hit = hit_block_data;
        case ( memreq_len_reg )
            2'b01: write_data_hit[(word_idx*32 + byte_off*8) +: 8]  = memreq_data_reg[7:0];
            2'b10: write_data_hit[(word_idx*32 + byte_off*8) +: 16] = memreq_data_reg[15:0];
            2'b11: write_data_hit[(word_idx*32 + byte_off*8) +: 24] = memreq_data_reg[23:0];
            2'b00: write_data_hit[(word_idx*32)              +: 32] = memreq_data_reg[31:0];
        endcase
    end
    wire [`D_SET_SIZE-1:0] write_data_hit_o = 
        hit_way_mux_sel ? {write_data_hit, read_data0}    
                        : {read_data1, write_data_hit};   

    // write miss
    reg [`BLK_SIZE-1:0] write_data_miss;
    always@ (*) begin
        write_data_miss = refill_data;
        if ( memreq_type_reg == `WRITE ) begin
            case ( memreq_len_reg )
                2'b01: write_data_miss[(word_idx*32 + byte_off*8) +: 8]  = memreq_data_reg[7:0];
                2'b10: write_data_miss[(word_idx*32 + byte_off*8) +: 16] = memreq_data_reg[15:0];
                2'b11: write_data_miss[(word_idx*32 + byte_off*8) +: 24] = memreq_data_reg[23:0];
                2'b00: write_data_miss[(word_idx*32)              +: 32] = memreq_data_reg[31:0];
            endcase
        end
    end
    
    wire [`D_SET_SIZE-1:0] write_data_miss_o =
        victim_way_reg ? { write_data_miss, read_data_surv_reg }    
                       : { read_data_surv_reg, write_data_miss };   

    // select write data
    wire [`D_SET_SIZE-1:0] write_data_mux_out = 
        write_data_mux_sel ? write_data_miss_o : write_data_hit_o;

    // Write Back Tag Logic
    wire [22:0] new_tagS_miss = { memreq_addr_reg[31:`OFF_BITS+`IDX_BITS], 1'b1,
                                 (memreq_type_reg == `WRITE) };
    wire [46:0] write_tagS_miss =
        victim_way_reg ? { 1'b0, new_tagS_miss, read_tagS_surv_reg }    
                       : { 1'b1, read_tagS_surv_reg, new_tagS_miss };   

    // Determine effective dirty bit based on write operation or dirty refill from VC
    reg vc_refill_dirty_reg;
    always @(posedge clk) if (state == READ_CACHE) vc_refill_dirty_reg <= vc_lookup_dirty;

    wire effective_dirty_bit = (memreq_type_reg == `WRITE) || (vc_hit_sel && vc_refill_dirty_reg);

    wire [22:0] new_tagS_miss_vc_aware = { memreq_addr_reg[31:`OFF_BITS+`IDX_BITS], 1'b1, effective_dirty_bit };
    
    wire [46:0] write_tagS_miss_vc =
        victim_way_reg ? { 1'b0, new_tagS_miss_vc_aware, read_tagS_surv_reg }    
                       : { 1'b1, read_tagS_surv_reg, new_tagS_miss_vc_aware }; 

    // Hit Logic
    wire [22:0] new_tagS_hit = { memreq_addr_reg[31:`OFF_BITS+`IDX_BITS], 1'b1,
                                 (memreq_type_reg == `WRITE) | (hit_way_mux_sel ? dirty1_bit : dirty0_bit) };
    wire [46:0] write_tagS_hit =
        hit_way_mux_sel ? { 1'b0, new_tagS_hit, read_tagS0 }    
                        : { 1'b1, read_tagS1, new_tagS_hit };   

    wire [46:0] write_tagS = write_data_mux_sel ? write_tagS_miss_vc  
                                                : write_tagS_hit;     

    // refill address
    wire [31:0] refill_addr = { memreq_addr_reg[31:6], refill_counter, 2'b00 };

    // [VC Integration] Write Back Address / Data Logic
    reg [`VC_TAG_BITS-1:0] vc_evict_tag_reg;
    reg [`BLK_SIZE-1:0] vc_evict_data_reg;
    
    always @(posedge clk) begin
        // Latch VC eviction data on cache miss during READ_CACHE
        if (state == READ_CACHE && miss_now_d) begin 
             vc_evict_tag_reg  <= vc_evict_tag;
             vc_evict_data_reg <= vc_evict_data;
        end
    end

    wire [31:0] wb_addr = { vc_evict_tag_reg, wb_counter, 2'b00 };
    wire [31:0] wb_data = vc_evict_data_reg[wb_counter*32 +: 32];

    //------------------------------------------------------------------------
    // Sequential logic
    //------------------------------------------------------------------------

    // store memreq message
    always@ ( posedge clk ) begin
        if (reset) begin
            memreq_type_reg <= 1'b0;
            memreq_addr_reg <= 32'b0;
            memreq_len_reg  <= 2'b0;
            memreq_data_reg <= 32'b0;
        end else if ( memreq_en ) begin
            memreq_type_reg <= memreq_type;
            memreq_addr_reg <= memreq_addr;
            memreq_len_reg  <= memreq_len;
            memreq_data_reg <= memreq_data;
        end
    end

    // store data if missing (L1 Victim Data)
    wire hit0_now  = tag0_match && valid0_bit;
    wire hit1_now  = tag1_match && valid1_bit;
    wire miss_now_d = ~(hit0_now || hit1_now);

    always@ ( posedge clk ) begin
        if (reset) begin    
            read_data_vc_reg   <= {`BLK_SIZE{1'b0}};
            read_data_surv_reg <= {`BLK_SIZE{1'b0}};
            victim_way_reg     <= 1'b0;
            read_tagS_vc_reg   <= 23'b0;
            read_tagS_surv_reg <= 23'b0;
        end else if (state == READ_CACHE && miss_now_d) begin // READ_CACHE
            read_data_vc_reg   <= read_data_vc;
            read_data_surv_reg <= read_data_surv;
            victim_way_reg     <= victim_way;
            read_tagS_vc_reg   <= read_tagS_vc;
            read_tagS_surv_reg <= read_tagS_surv;
        end
    end

    // refill counter 
    always@ ( posedge clk ) begin
        if ( reset ) begin
            refill_counter <= 4'd0;
        end else if ( refill_cnt_clr ) begin
            refill_counter <= 4'd0;
        end else if ( refill_cnt_en  ) begin
            refill_counter <= refill_counter + 1 ;
        end
    end

    // refill data
    // [VC Integration] Load from VC immediately on VC hit, else load serially from memory
    always@ ( posedge clk ) begin
        if ( reset ) begin
            refill_data <= {`BLK_SIZE{1'b0}};
        end else if ( vc_hit_sel ) begin
            refill_data <= vc_lookup_data; 
        end else if ( refill_cnt_en ) begin
            refill_data[refill_counter*32 +: 32] <= cacheresp_data;
        end
    end

    // write back counter 
    always@ ( posedge clk ) begin
        if ( reset ) begin
            wb_counter <= 4'd0;
        end else if ( wb_cnt_clr ) begin
            wb_counter <= 4'd0;
        end else if ( wb_cnt_en ) begin
            wb_counter <= wb_counter + 1 ;
        end
    end

    //------------------------------------------------------------------------
    // FSM output message
    //------------------------------------------------------------------------
    
    localparam IDLE           = 3'b000;
    localparam READ_CACHE     = 3'b001;
    localparam UPDATE_CACHE   = 3'b010;
    localparam READ_MEM_REQ   = 3'b011;
    localparam READ_MEM_RESP  = 3'b100;
    localparam WB_MEM_REQ     = 3'b101;
    localparam WB_MEM_RESP    = 3'b110;
    localparam DONE           = 3'b111;

    reg [34:0] memresp_msg_reg; 
    reg [66:0] cachereq_msg_reg;

    always @(*) begin
      memresp_msg_reg  = 35'b0;
      cachereq_msg_reg = 67'b0;

      case ( state )
        IDLE: begin end

        READ_CACHE: begin
            if ( (tag0_match && valid0_bit && (type==`READ)) || 
                 (tag1_match && valid1_bit && (type==`READ)) ) begin
                    memresp_msg_reg[`VC_MEM_RESP_MSG_TYPE_FIELD(32)] = `VC_MEM_RESP_MSG_TYPE_READ;
                    memresp_msg_reg[`VC_MEM_RESP_MSG_LEN_FIELD(32)]  = memreq_len_reg;
                    memresp_msg_reg[`VC_MEM_RESP_MSG_DATA_FIELD(32)] = read_data_hit;
            end
        end

        UPDATE_CACHE, DONE: begin
            memresp_msg_reg[`VC_MEM_RESP_MSG_TYPE_FIELD(32)] = memreq_type_reg ? `VC_MEM_RESP_MSG_TYPE_WRITE
                                                                               : `VC_MEM_RESP_MSG_TYPE_READ;
            memresp_msg_reg[`VC_MEM_RESP_MSG_LEN_FIELD(32)]  = memreq_len_reg;
            memresp_msg_reg[`VC_MEM_RESP_MSG_DATA_FIELD(32)] = (memreq_type_reg==`READ) ? read_data_miss
                                                                                        : 32'b0;
        end

        READ_MEM_REQ: begin
            cachereq_msg_reg[`VC_MEM_REQ_MSG_TYPE_FIELD(32,32)] = `VC_MEM_REQ_MSG_TYPE_READ;
            cachereq_msg_reg[`VC_MEM_REQ_MSG_ADDR_FIELD(32,32)] = refill_addr;
            cachereq_msg_reg[`VC_MEM_REQ_MSG_LEN_FIELD(32,32)]  = 2'b00; 
            cachereq_msg_reg[`VC_MEM_REQ_MSG_DATA_FIELD(32,32)] = 32'b0;
        end

        WB_MEM_REQ: begin
            cachereq_msg_reg[`VC_MEM_REQ_MSG_TYPE_FIELD(32,32)] = `VC_MEM_REQ_MSG_TYPE_WRITE;
            cachereq_msg_reg[`VC_MEM_REQ_MSG_ADDR_FIELD(32,32)] = wb_addr;
            cachereq_msg_reg[`VC_MEM_REQ_MSG_LEN_FIELD(32,32)]  = 2'b00;
            cachereq_msg_reg[`VC_MEM_REQ_MSG_DATA_FIELD(32,32)] = wb_data;
        end
        default: begin end
      endcase
    end

    assign memresp_msg   = memresp_msg_reg;
    assign cachereq_msg  = cachereq_msg_reg;

    //------------------------------------------------------------------------
    // RAM Modules
    //------------------------------------------------------------------------
    vc_RAM_rst_1w1r_pf #(.DATA_SZ(`D_SET_SIZE), .ENTRIES(32), .ADDR_SZ(`IDX_BITS), .RESET_VALUE(0)) _data (
        .clk(clk), .reset_p(reset),
        .raddr(index_eff), .rdata(read_data),
        .wen_p(data_wen), .waddr_p(index_eff), .wdata_p(write_data_mux_out)
    ); 

    vc_RAM_rst_1w1r_pf #(.DATA_SZ(47), .ENTRIES(32), .ADDR_SZ(`IDX_BITS), .RESET_VALUE(0)) _tag (
        .clk(clk), .reset_p(reset),
        .raddr(index_eff), .rdata(read_tagS),
        .wen_p(tag_wen), .waddr_p(index_eff), .wdata_p(write_tagS)
    );

endmodule


//------------------------------------------------------------------------
// Control Unit
//------------------------------------------------------------------------

module riscv_CacheAltCtrl (
    input          clk,
    input          reset,

    // CPU and memory interface
    input           memreq_val,       
    output          memreq_rdy,       
    output          memresp_val,      
    input           memresp_rdy,      
    output          cachereq_val,     
    input           cachereq_rdy,     
    input           cacheresp_val,    
    output          cacheresp_rdy,
    
    input           type,             
    input           tag0_match,       
    input           tag1_match,       
    input           valid0_bit,       
    input           valid1_bit,       
    input           dirty0_bit,       
    input           dirty1_bit,       
    input           victim_way,       
    input  [3:0]    refill_counter,   
    input  [3:0]    wb_counter,       

    // [VC Integration]
    input           vc_hit,
    input           vc_evict_valid,
    input           vc_evict_dirty,

    output [2:0]    state,            
    output          memreq_en,        
    output          tag_wen,          
    output          data_wen,         
    output          write_data_mux_sel, 
    output          miss,             
    output          refill_cnt_en,    
    output          refill_cnt_clr,   
    output          wb_cnt_en,        
    output          wb_cnt_clr,       
    output          hit_way_mux_sel,

    // [VC Integration] Outputs
    output          vc_lookup_en,
    output          vc_pop_hit,
    output          vc_insert_en,
    output          vc_hit_sel,
    output          vc_wb_sel
);

    // Hit Logic
    wire hit0           = tag0_match && valid0_bit;
    wire hit1           = tag1_match && valid1_bit;
    wire hit_and_read   = (hit0 || hit1) && (type==`READ);
    wire hit_and_write  = (hit0 || hit1) && (type==`WRITE);
    wire miss_now       = ~(hit0 || hit1);

    assign memreq_en = memreq_val && memreq_rdy;

    // Miss Register
    reg miss_reg;
    always @(posedge clk) begin
        if (reset)                         miss_reg <= 1'b0;
        else if ((curr_state == READ_CACHE))   miss_reg <= miss_now;  
        else if (curr_state == IDLE)     miss_reg <= 1'b0; 
    end
    assign miss = miss_reg;

    // FSM
    localparam IDLE           = 3'b000;
    localparam READ_CACHE     = 3'b001;
    localparam UPDATE_CACHE   = 3'b010;
    localparam READ_MEM_REQ   = 3'b011;
    localparam READ_MEM_RESP  = 3'b100;
    localparam WB_MEM_REQ     = 3'b101;
    localparam WB_MEM_RESP    = 3'b110;
    localparam DONE           = 3'b111;

    reg [2:0] curr_state, next_state;

    always@ ( posedge clk ) begin
        if ( reset ) curr_state <= IDLE;
        else         curr_state <= next_state;
    end
    assign state = curr_state;

    wire last_refill    = (refill_counter == `REFILL_CNT_MAX);
    wire last_wb        = (wb_counter     == `WB_CNT_MAX);

    // [VC Integration] Transition Logic
    always@ (*) begin
        case ( curr_state )
            IDLE:       next_state = ( memreq_val ) ? READ_CACHE : IDLE;

            READ_CACHE: begin
                if (hit_and_read)  next_state = READ_CACHE;
                else if (hit_and_write) next_state = UPDATE_CACHE;
                else begin
                    // MISS Case
                    if (vc_hit) begin
                        // VC Hit: Swap data directly to UPDATE_CACHE
                        next_state = UPDATE_CACHE;
                    end else begin
                        // VC Miss: Insert L1 victim, check for eviction
                        if (vc_evict_valid && vc_evict_dirty)
                             next_state = WB_MEM_REQ; // Write back VC's evicted data
                        else
                             next_state = READ_MEM_REQ; // Just fetch new data
                    end
                end
            end

            WB_MEM_REQ:    next_state = cachereq_rdy ? WB_MEM_RESP : WB_MEM_REQ;
            WB_MEM_RESP:   next_state = (cacheresp_val && last_wb) ? READ_MEM_REQ :
                                        cacheresp_val              ? WB_MEM_REQ : WB_MEM_RESP;

            READ_MEM_REQ:  next_state = cachereq_rdy ? READ_MEM_RESP : READ_MEM_REQ;
            READ_MEM_RESP: next_state = (cacheresp_val && last_refill) ? UPDATE_CACHE :
                                        cacheresp_val                  ? READ_MEM_REQ : READ_MEM_RESP;

            UPDATE_CACHE:  next_state = DONE;
            DONE:          next_state = memresp_rdy ? IDLE : DONE;
            default:       next_state = IDLE;
        endcase
    end

    // Control Outputs
    reg memreq_rdy_reg, memresp_val_reg, cachereq_val_reg, cacheresp_rdy_reg;
    reg hit_way_mux_sel_reg, tag_wen_reg, data_wen_reg, write_data_mux_sel_reg;
    reg refill_cnt_en_reg, refill_cnt_clr_reg, wb_cnt_en_reg, wb_cnt_clr_reg;
    
    // [VC Integration] Control Regs
    reg vc_lookup_en_reg, vc_pop_hit_reg, vc_insert_en_reg, vc_hit_sel_reg, vc_wb_sel_reg;
    reg hit_way_reg;
    reg vc_hit_latched; // Remember if we hit in VC

    always @(posedge clk) begin
        if (reset) begin 
            hit_way_reg <= 1'b0;
            vc_hit_latched <= 1'b0;
        end else if (curr_state == READ_CACHE) begin
            hit_way_reg <= hit1; 
            if (miss_now && vc_hit) vc_hit_latched <= 1'b1;
            else if (!miss_now) vc_hit_latched <= 1'b0;
            else vc_hit_latched <= 1'b0;
        end
    end

    always@ (*) begin
        memreq_rdy_reg = 0; memresp_val_reg = 0; cachereq_val_reg = 0; cacheresp_rdy_reg = 0;
        hit_way_mux_sel_reg = 0; tag_wen_reg = 0; data_wen_reg = 0; write_data_mux_sel_reg = 0;
        refill_cnt_en_reg = 0; refill_cnt_clr_reg = 0; wb_cnt_en_reg = 0; wb_cnt_clr_reg = 0;
        
        // VC defaults
        vc_lookup_en_reg = 0; vc_pop_hit_reg = 0; vc_insert_en_reg = 0; 
        vc_hit_sel_reg = 0; vc_wb_sel_reg = 0;

        case ( curr_state )
            IDLE: memreq_rdy_reg = 1;

            READ_CACHE: begin
                hit_way_mux_sel_reg = hit1;
                vc_lookup_en_reg = 1'b1; // Always lookup VC
                
                if ( hit_and_read ) begin
                    memresp_val_reg = 1;
                    memreq_rdy_reg  = memresp_rdy;
                    tag_wen_reg     = 1; 
                end else if ( hit_and_write ) begin
                    // Wait for update
                end else begin
                    // Miss
                    refill_cnt_clr_reg = 1;
                    wb_cnt_clr_reg     = 1;
                    
                    if (vc_hit) begin
                        // L1 Miss, VC Hit
                        vc_pop_hit_reg   = 1; // Remove from VC
                        vc_insert_en_reg = 1; // Move L1 victim to VC
                        vc_hit_sel_reg   = 1; // Mux signal to load VC data into Refill reg
                    end else begin
                        // L1 Miss, VC Miss
                        vc_insert_en_reg = 1; // Move L1 victim to VC
                        // If VC evicts, it will be handled in next state transitions
                    end
                end
            end

            WB_MEM_REQ: begin
                cachereq_val_reg = 1;
                cacheresp_rdy_reg = 1;
                vc_wb_sel_reg = 1; // Use VC eviction data
                if (cacheresp_val) begin 
                    wb_cnt_en_reg = 1;
                    if ( last_wb ) wb_cnt_clr_reg = 1;
                end
            end

            WB_MEM_RESP: begin
                cacheresp_rdy_reg = 1;
                if ( cacheresp_val ) begin
                    wb_cnt_en_reg = 1;
                    if ( last_wb ) wb_cnt_clr_reg = 1; 
                end
            end

            READ_MEM_REQ: begin
                cachereq_val_reg = 1;
                cacheresp_rdy_reg = 1;
                if (cacheresp_val) begin
                    refill_cnt_en_reg = 1;
                    if ( last_refill ) refill_cnt_clr_reg = 1;
                end
            end

            READ_MEM_RESP: begin
                cacheresp_rdy_reg = 1;
                if ( cacheresp_val ) begin
                    refill_cnt_en_reg = 1;
                    if ( last_refill ) refill_cnt_clr_reg = 1;
                end
            end

            UPDATE_CACHE: begin
                hit_way_mux_sel_reg    = hit_way_reg;
                tag_wen_reg            = 1;
                data_wen_reg           = 1;
                write_data_mux_sel_reg = miss;
                // If we came here from VC Hit, miss is true, write_data_mux selects refill_data
            end

            DONE: memresp_val_reg = 1;
        endcase
    end

    // Assign outputs
    assign memreq_rdy = memreq_rdy_reg;
    assign memresp_val = memresp_val_reg;
    assign cachereq_val = cachereq_val_reg;
    assign cacheresp_rdy = cacheresp_rdy_reg;
    assign hit_way_mux_sel = hit_way_mux_sel_reg;
    assign tag_wen = tag_wen_reg;
    assign data_wen = data_wen_reg;
    assign write_data_mux_sel = write_data_mux_sel_reg;
    assign refill_cnt_en = refill_cnt_en_reg;
    assign refill_cnt_clr = refill_cnt_clr_reg;
    assign wb_cnt_en = wb_cnt_en_reg;
    assign wb_cnt_clr = wb_cnt_clr_reg;
    
    assign vc_lookup_en = vc_lookup_en_reg;
    assign vc_pop_hit   = vc_pop_hit_reg;
    assign vc_insert_en = vc_insert_en_reg;
    assign vc_hit_sel   = vc_hit_sel_reg;
    assign vc_wb_sel    = vc_wb_sel_reg;

endmodule

`endif /* RISCV_CACHE_ALT_V */
