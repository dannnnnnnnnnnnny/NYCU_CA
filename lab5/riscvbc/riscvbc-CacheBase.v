//====================================================================================
// Cache Base Design (Feel free to create your own design if you have a better one)
//====================================================================================

`ifndef RISCV_CACHE_BASE_V
`define RISCV_CACHE_BASE_V

`include "riscvbc-CacheMsg.v"
`include "vc-RAMs.v"

module riscv_CacheBase (
    input clk,
    input reset,

    // CPU <-> Cache

    input                                  memreq_val,
    output                                 memreq_rdy,  
    input  [`VC_MEM_REQ_MSG_SZ(32,32)-1:0] memreq_msg,

    output                                 memresp_val,
    input                                  memresp_rdy,
    output [`VC_MEM_RESP_MSG_SZ(32)-1:0]   memresp_msg,

    // Cache <-> Memory

    output                                 cachereq_val,
    input                                  cachereq_rdy,
    output [`VC_MEM_REQ_MSG_SZ(32,32)-1:0] cachereq_msg,

    input                                  cacheresp_val,
    output                                 cacheresp_rdy,
    input  [`VC_MEM_RESP_MSG_SZ(32)-1:0]   cacheresp_msg
);

/* Uncomment the following code when you start working on the I-cache */

wire       memreq_en;
wire       tag_wen;
wire       data_wen;
wire       write_data_mux_sel; // 寫 data 用 hit 資料 or miss refill 資料
wire       miss;               // 這次是否 cache mis 
wire       refill_cnt_en;
wire       refill_cnt_clr;

wire [2:0] state;
wire       type;               // read or write
wire       tag_match;          // tag 是否命中
wire       valid_bit;          // 讀出來那個 cache line 的狀態
wire       dirty_bit;          // 讀出來那個 cache line 的狀態
wire [3:0] refill_counter;     // 0~15，因為一個 block 有 16 個 word   

riscv_CacheBaseDpath dpath
(
    .clk                   (clk),
    .reset                 (reset),
      
    .memreq_msg            (memreq_msg),
    .cacheresp_msg         (cacheresp_msg),
    .memresp_msg           (memresp_msg),
    .cachereq_msg          (cachereq_msg),    
      
    .state                 (state),
    .memreq_en             (memreq_en),
    .tag_wen               (tag_wen),
    .data_wen              (data_wen),  
    .write_data_mux_sel    (write_data_mux_sel),
    .miss                  (miss),
    .refill_cnt_en         (refill_cnt_en),    
    .refill_cnt_clr        (refill_cnt_clr),             

    .type                  (type),
    .tag_match             (tag_match),      
    .valid_bit             (valid_bit),
    .dirty_bit             (dirty_bit),        
    .refill_counter        (refill_counter)     
);

riscv_CacheBaseCtrl ctrl
(
    .clk                   (clk),
    .reset                 (reset),
      
    .memreq_val            (memreq_val),
    .memreq_rdy            (memreq_rdy),  
    .memresp_val           (memresp_val),
    .memresp_rdy           (memresp_rdy),    
    .cachereq_val          (cachereq_val),
    .cachereq_rdy          (cachereq_rdy),
    .cacheresp_val         (cacheresp_val),
    .cacheresp_rdy         (cacheresp_rdy),
         
    .type                  (type),
    .tag_match             (tag_match),          
    .valid_bit             (valid_bit),
    .dirty_bit             (dirty_bit),      
    .refill_counter        (refill_counter),        
      
    .state                 (state),
    .memreq_en             (memreq_en),
    .tag_wen               (tag_wen),
    .data_wen              (data_wen),    
    .write_data_mux_sel    (write_data_mux_sel),
    .miss                  (miss),    
    .refill_cnt_en         (refill_cnt_en),    
    .refill_cnt_clr        (refill_cnt_clr)
);

endmodule

//------------------------------------------------------------------------
// Datapath
//------------------------------------------------------------------------

// 1. 從 CPU memreq 取出欄位
// 2. 從地址切出 offset / index / tag
// 3. 去 tag RAM / data RAM 讀出一整個 block
// 4. 做 tag compare、讀取 valid/dirty bit
// 5. 在 hit/miss 時選對的資料或 merge 寫入資料
// 6. 在 miss refill 時，把多次 memory response 組成一整個 block

module riscv_CacheBaseDpath (
    input         clk,
    input         reset,

    // msg
    input  [`VC_MEM_REQ_MSG_SZ(32,32)-1:0] memreq_msg,
    input  [`VC_MEM_RESP_MSG_SZ(32)-1:0]   cacheresp_msg,
    output [`VC_MEM_RESP_MSG_SZ(32)-1:0]   memresp_msg,
    output [`VC_MEM_REQ_MSG_SZ(32,32)-1:0] cachereq_msg,

    // control singal
    input      [2:0]  state,               // FSM state
    input             memreq_en,           // memreq enable
    input             tag_wen,             // tag cache write enable
    input             data_wen,            // data cache write enable
    input             write_data_mux_sel,  // write data is hit data or miss data
    input             miss,                // cache miss
    input             refill_cnt_en,       // refill counter enable
    input             refill_cnt_clr,      // refill counter clear

    output            type,                // read or write
    output            tag_match,           // tag is match
    output            valid_bit,           // cache block is valid
    output            dirty_bit,           // cache block is dirty
    output reg [3:0]  refill_counter       // refill counter 
);

//------------------------------------------------------------------------
// Combinational logic
//------------------------------------------------------------------------

// message：cache 從 CPU 收到的請求
wire        memreq_type = memreq_msg[`VC_MEM_REQ_MSG_TYPE_FIELD(32,32)];           
wire [31:0] memreq_addr = memreq_msg[`VC_MEM_REQ_MSG_ADDR_FIELD(32,32)]; 
wire [1:0]  memreq_len  = memreq_msg[`VC_MEM_REQ_MSG_LEN_FIELD(32,32)];
wire [31:0] memreq_data = memreq_msg[`VC_MEM_REQ_MSG_DATA_FIELD(32,32)];

// message：cache 從 memory 拿到的回應 (* 16 次)
wire [31:0] cacheresp_data = cacheresp_msg[31:0];


// 1) 在 datapath 加一個旗標：握手之後鎖住地址，回到 IDLE 清掉
reg req_locked;
always @(posedge clk) begin
  if (reset)             req_locked <= 1'b0;
  else if (memreq_en)    req_locked <= 1'b1;  // 一旦握手，之後都用 latched
  else if (state==IDLE)  req_locked <= 1'b0;  // 新交易開始前解鎖
end

// 2) 只在 READ_CACHE 且尚未鎖定時用 live bus，其餘一律用 latched
wire use_reg_addr = (state != READ_CACHE) || req_locked;

wire [31:0]          addr_eff   = use_reg_addr ? memreq_addr_reg : memreq_addr;
wire [`IDX_BITS-1:0] index_eff  = addr_eff[`OFF_BITS+`IDX_BITS-1:`OFF_BITS];
wire [`TAG_BITS-1:0] tag_eff    = addr_eff[31:`OFF_BITS+`IDX_BITS];
wire [`OFF_BITS-1:0] offset_eff = addr_eff[`OFF_BITS-1:0];

wire [`OFF_BITS-3:0] word_idx = offset_eff[`OFF_BITS-1:2];
wire [1:0]           byte_off = offset_eff[1:0];


// extract tag and status bits
wire [`TAG_BITS-1:0] read_tag  = read_tagS[22:2];
assign               valid_bit = read_tagS[1];
assign               dirty_bit = read_tagS[0];

// compare tag
assign tag_match = ( tag_eff == read_tag );

// output request type to control
assign type = memreq_type_reg;

// read hit 時，從 cache 依照 CPU 的請求讀出的 block，擷取出 CPU 要的資料
reg [31:0] read_data_hit;
always@ ( * ) begin
    case ( memreq_len_reg )
        // bus[start +: width] 表示從 bit start 開始，往高位取 width 個 bits
        2'b01: read_data_hit = read_data[(word_idx*32 + byte_off*8) +: 8]; 
        2'b10: read_data_hit = read_data[(word_idx*32 + byte_off*8) +: 16];
        2'b11: read_data_hit = read_data[(word_idx*32 + byte_off*8) +: 24];
        2'b00: read_data_hit = read_data[(word_idx*32)              +: 32];
    endcase
end

// read miss 時，從 mem. 依照 CPU 的請求讀出的 block (refill_data)，擷取出 CPU 要的資料
reg [31:0] read_data_miss;
always@ ( * ) begin
    case ( memreq_len_reg )
        2'b01: read_data_miss = refill_data[(word_idx*32 + byte_off*8) +: 8];
        2'b10: read_data_miss = refill_data[(word_idx*32 + byte_off*8) +: 16];
        2'b11: read_data_miss = refill_data[(word_idx*32 + byte_off*8) +: 24];
        2'b00: read_data_miss = refill_data[(word_idx*32)              +: 32];
    endcase
end

// write hit 時，依照 CPU 的請求將資料寫到對應的 cache block 中的特定位址
reg [`BLK_SIZE-1:0] write_data_hit;
always@ ( * ) begin
    write_data_hit = read_data;
    case ( memreq_len_reg )
        2'b01: write_data_hit[(word_idx*32 + byte_off*8) +: 8]  = memreq_data_reg[7:0];
        2'b10: write_data_hit[(word_idx*32 + byte_off*8) +: 16] = memreq_data_reg[15:0];
        2'b11: write_data_hit[(word_idx*32 + byte_off*8) +: 24] = memreq_data_reg[23:0];
        2'b00: write_data_hit[(word_idx*32)              +: 32] = memreq_data_reg[31:0];
    endcase
end

// write miss 時，依照 CPU 的請求將資料寫到對應的 cache block 中的特定位址 (write allocate)
reg [`BLK_SIZE-1:0] write_data_miss;
always@ ( * ) begin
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

wire [`BLK_SIZE-1:0] write_data_mux_out = ( write_data_mux_sel ) ? write_data_miss : write_data_hit;

// set write tagS：
//     tag RAM 的 23bit 資料格式 = {tag, valid, dirty}
wire [22:0] write_tagS = { memreq_addr_reg[31:`OFF_BITS+`IDX_BITS], 1'b1, (memreq_type_reg==`WRITE) };

// refill address：
//     memreq_addr_reg[31:6]：block address
//     refill_counter：block 中的第幾個 word (一次傳一個 word，共傳 64B/4B = 16 次)
wire [31:0] refill_addr = { memreq_addr_reg[31:6], refill_counter, 2'b00 };

//------------------------------------------------------------------------
// Sequential logic
//------------------------------------------------------------------------

// store data if missing
reg        memreq_type_reg;     
reg [31:0] memreq_addr_reg;
reg [1:0]  memreq_len_reg; 
reg [31:0] memreq_data_reg;
always@ ( posedge clk ) begin
    if (reset) begin
        memreq_type_reg <= 1'b0;
        memreq_addr_reg <= 32'b0;
        memreq_len_reg  <= 2'b00;
        memreq_data_reg <= 32'b0;
    end else if ( memreq_en ) begin
        memreq_type_reg <= memreq_type;
        memreq_addr_reg <= memreq_addr;
        memreq_len_reg  <= memreq_len;
        memreq_data_reg <= memreq_data;
    end
end

// store data when missing
reg [`BLK_SIZE-1:0] read_data_reg;
reg [22:0]          read_tagS_reg;
always@ ( posedge clk ) begin
    if (reset) begin
        read_data_reg  <= {`BLK_SIZE{1'b0}};
        read_tagS_reg  <= 23'b0;
    end else if ( miss ) begin
        read_data_reg <= read_data;
        read_tagS_reg <= read_tagS;
    end
end

// refill counter
always@ ( posedge clk ) begin
    if ( reset ) begin
        refill_counter <= 4'd0;
    end else if ( refill_cnt_clr ) begin
        refill_counter <= 4'd0;
    end else if ( refill_cnt_en ) begin
        refill_counter <= refill_counter + 1;
    end
end

// refill data 
reg [`BLK_SIZE-1:0] refill_data;
always@ ( posedge clk ) begin
    if ( reset ) begin
        refill_data <= {`BLK_SIZE{1'b0}};
    end 
    else if ( refill_cnt_en ) begin
        refill_data[refill_counter*32 +: 32] <= cacheresp_data;
    end
end

//------------------------------------------------------------------------
// FSM output msg
//------------------------------------------------------------------------

localparam IDLE           = 3'b000;
localparam READ_CACHE     = 3'b001;
localparam UPDATE_CACHE   = 3'b010;
localparam READ_MEM_REQ   = 3'b011;
localparam READ_MEM_RESP  = 3'b100;
localparam DONE           = 3'b101;

reg [34:0] memresp_msg_reg; 
reg [66:0] cachereq_msg_reg;

// 依 FSM 狀態組出要送給 CPU 或記憶體的訊息
always@ (*) begin

    memresp_msg_reg   = 35'b0;
    cachereq_msg_reg  = 67'b0;

    case ( state )
        IDLE: begin
            memresp_msg_reg   = 35'b0;
            cachereq_msg_reg  = 67'b0;        
        end

        READ_CACHE: begin
            // 讀命中才組 CPU 回應
            if ( tag_match && valid_bit && (type==`READ) ) begin
                memresp_msg_reg[`VC_MEM_RESP_MSG_TYPE_FIELD(32)] = `VC_MEM_RESP_MSG_TYPE_READ;
                memresp_msg_reg[`VC_MEM_RESP_MSG_LEN_FIELD(32)]  = memreq_len_reg;
                memresp_msg_reg[`VC_MEM_RESP_MSG_DATA_FIELD(32)] = read_data_hit;
            end
        end

        UPDATE_CACHE: begin
            memresp_msg_reg[`VC_MEM_RESP_MSG_TYPE_FIELD(32)] = memreq_type_reg ? `VC_MEM_RESP_MSG_TYPE_WRITE
                                                                               : `VC_MEM_RESP_MSG_TYPE_READ;
            memresp_msg_reg[`VC_MEM_RESP_MSG_LEN_FIELD(32)]  = memreq_len_reg;
            memresp_msg_reg[`VC_MEM_RESP_MSG_DATA_FIELD(32)] = (memreq_type_reg==`READ) ? read_data_miss 
                                                                                        : 32'b0;
        end

        DONE: begin
            memresp_msg_reg[`VC_MEM_RESP_MSG_TYPE_FIELD(32)] = memreq_type_reg ? `VC_MEM_RESP_MSG_TYPE_WRITE
                                                                               : `VC_MEM_RESP_MSG_TYPE_READ;
            memresp_msg_reg[`VC_MEM_RESP_MSG_LEN_FIELD(32)]  = memreq_len_reg;
            memresp_msg_reg[`VC_MEM_RESP_MSG_DATA_FIELD(32)] = (memreq_type_reg==`READ) ? read_data_miss 
                                                                                        : 32'b0;
        end

        READ_MEM_REQ: begin
            cachereq_msg_reg[`VC_MEM_REQ_MSG_TYPE_FIELD(32,32)] = `VC_MEM_REQ_MSG_TYPE_READ;
            cachereq_msg_reg[`VC_MEM_REQ_MSG_ADDR_FIELD(32,32)] = refill_addr;
            cachereq_msg_reg[`VC_MEM_REQ_MSG_LEN_FIELD(32,32)]  = 2'b00;  // 設 2'b00：代表讀取一整個 32b word
            cachereq_msg_reg[`VC_MEM_REQ_MSG_DATA_FIELD(32,32)] = 32'b0;  // read 請求不需帶資料
        end

        default: begin end     
    endcase
end

assign memresp_msg   = memresp_msg_reg;
assign cachereq_msg  = cachereq_msg_reg;

//------------------------------------------------------------------------
// I-cache RAM module
//------------------------------------------------------------------------

wire [22:0]          read_tagS;
wire [`BLK_SIZE-1:0] read_data;

// direct-mapped
vc_RAM_rst_1w1r_pf #(
    .DATA_SZ     (`BLK_SIZE),
    .ENTRIES     (32),
    .ADDR_SZ     (`IDX_BITS),
    .RESET_VALUE (0)
) _data (
    .clk     (clk),
    .reset_p (reset),
    .raddr   (index_eff),
    .rdata   (read_data),
    .wen_p   (data_wen),
    .waddr_p (index_eff),
    .wdata_p (write_data_mux_out)
); 

vc_RAM_rst_1w1r_pf #(
    .DATA_SZ     (23),
    .ENTRIES     (32),
    .ADDR_SZ     (`IDX_BITS),
    .RESET_VALUE (0)
) _tag (
    .clk     (clk),
    .reset_p (reset),
    .raddr   (index_eff),
    .rdata   (read_tagS),
    .wen_p   (tag_wen),
    .waddr_p (index_eff),
    .wdata_p (write_tagS)
);

endmodule




//------------------------------------------------------------------------
// Control Logic
//------------------------------------------------------------------------

module riscv_CacheBaseCtrl (
    input         clk,
    input         reset,

    // CPU and memory interface
    input          memreq_val,
    output         memreq_rdy,  
    output         memresp_val,
    input          memresp_rdy,    
    output         cachereq_val,
    input          cachereq_rdy,
    input          cacheresp_val,
    output         cacheresp_rdy,
   
    input          type,                // read or write
    input          tag_match,           // tag is match
    input          valid_bit,           // cache block is valid
    input          dirty_bit,           // cache block is dirty
    input   [3:0]  refill_counter,      // refill counter    

    output  [2:0]  state,               // FSM state
    output         memreq_en,           // memreq enable
    output         tag_wen,             // tag cache write enable
    output         data_wen,            // data cache write enable
    output         write_data_mux_sel,  // write data is hit data or miss data
    output         miss,                // cache miss
    output         refill_cnt_en,       // refill counter enable
    output         refill_cnt_clr       // refill counter clear
); 

// val/rdy enable
assign memreq_en = memreq_val && memreq_rdy;

// miss signal
assign miss = (curr_state == READ_CACHE) && (~tag_match || ~valid_bit);

//------------------------------------------------------------------------
// FSM
//------------------------------------------------------------------------

localparam IDLE           = 3'b000;
localparam READ_CACHE     = 3'b001;
localparam UPDATE_CACHE   = 3'b010;
localparam READ_MEM_REQ   = 3'b011;
localparam READ_MEM_RESP  = 3'b100;
localparam DONE           = 3'b101;

reg [2:0] curr_state, next_state;


always@ ( posedge clk ) begin
    if (reset) curr_state <= IDLE;   // <-- 一定要有
    else       curr_state <= next_state;
end

assign state = curr_state;

wire hit_and_read  = tag_match && valid_bit && (type==`READ);
wire hit_and_write = tag_match && valid_bit && (type==`WRITE);
wire last_refill_word = (refill_counter == `REFILL_CNT_MAX);

// I-cache 的狀態轉移邏輯
always @(*) begin
    case ( curr_state )
        IDLE:           next_state = memreq_val    ? READ_CACHE : IDLE;

        READ_CACHE:     next_state = hit_and_read  ? READ_CACHE
                                   : hit_and_write ? UPDATE_CACHE
                                   :                 READ_MEM_REQ; // miss

        // 每次 request 一個 word，握手後就去等 response
        READ_MEM_REQ:   next_state = cachereq_rdy  ? READ_MEM_RESP : READ_MEM_REQ;

        // 收到一個 response，就看是不是第16個
        READ_MEM_RESP:  next_state = (cacheresp_val && last_refill_word) ? UPDATE_CACHE
                                   :  cacheresp_val                      ? READ_MEM_REQ
                                   :                                       READ_MEM_RESP;  

        UPDATE_CACHE:   next_state = DONE;

        DONE:           next_state = memresp_rdy ? IDLE : DONE;
        default:        next_state = IDLE;
    endcase
end

reg memreq_rdy_reg;
reg memresp_val_reg;
reg cachereq_val_reg;
reg cacheresp_rdy_reg;

reg refill_cnt_en_reg;
reg refill_cnt_clr_reg;
reg tag_wen_reg;
reg data_wen_reg;
reg write_data_mux_sel_reg;



reg [2:0] prev_state;
always @ ( posedge clk ) begin
    if ( reset ) begin
        prev_state <= IDLE;
    end 
    else begin
        prev_state <= curr_state;
    end
end

wire entering_READ_MEM_REQ = (prev_state == READ_CACHE) && (curr_state == READ_MEM_REQ);

// val/rdy output
always @(*) begin

    memreq_rdy_reg         = 1'b0;
    memresp_val_reg        = 1'b0;
    cachereq_val_reg       = 1'b0;
    cacheresp_rdy_reg      = 1'b0;

    refill_cnt_en_reg      = 1'b0;
    refill_cnt_clr_reg     = 1'b0;
    tag_wen_reg            = 1'b0;
    data_wen_reg           = 1'b0;
    write_data_mux_sel_reg = 1'b0;

    case ( curr_state )
        IDLE: begin
            memreq_rdy_reg = 1'b1;
        end

        READ_CACHE: begin
            if (hit_and_read) begin
                memresp_val_reg = 1'b1;
                memreq_rdy_reg  = memresp_rdy; // 允許 back-to-back 讀 hit
            end
            else if (hit_and_write) begin

            end
            else begin // miss, reset refill counter
                refill_cnt_clr_reg = 1'b1;
            end
        end

        // 每進來一次 READ_MEM_REQ，就是要送一筆新的 request
        READ_MEM_REQ: begin
            cachereq_val_reg = 1'b1;
            cacheresp_rdy_reg = 1'b1; // 準備接收 memory 的 response
        end

        // 在這個 state 才真正接收 memory 的資料
        READ_MEM_RESP: begin
            cacheresp_rdy_reg = 1'b1;
            if (cacheresp_val) begin
                refill_cnt_en_reg  = 1'b1;               // 包含最後一筆
                if (last_refill_word)
                    refill_cnt_clr_reg = 1'b1;             // 讓 counter 下拍歸零
            end
            
        end

        UPDATE_CACHE: begin
            tag_wen_reg            = 1'b1;
            data_wen_reg           = 1'b1;
            write_data_mux_sel_reg = ~tag_match || ~valid_bit; // miss 用 refill_data
        end

        DONE: begin
            memresp_val_reg = 1'b1;
        end
    endcase
end

assign memreq_rdy    = memreq_rdy_reg;
assign memresp_val   = memresp_val_reg;
assign cachereq_val  = cachereq_val_reg;
assign cacheresp_rdy = cacheresp_rdy_reg;

assign refill_cnt_en      = refill_cnt_en_reg;
assign refill_cnt_clr     = refill_cnt_clr_reg;
assign tag_wen            = tag_wen_reg;
assign data_wen           = data_wen_reg;
assign write_data_mux_sel = write_data_mux_sel_reg;

endmodule

`endif  /* RISCV_CACHE_BASE_V */
