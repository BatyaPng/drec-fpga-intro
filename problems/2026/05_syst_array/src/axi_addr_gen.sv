module axi_addr_gen #(
    parameter SIZE       = 4,
    parameter A_WIDTH    = 16,
    parameter C_WIDTH    = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter DATA_WIDTH = SIZE * A_WIDTH,
    parameter ADDR_WIDTH = 32,
    parameter ID_WIDTH   = 4,
    parameter R_DEPTH    = 2 * SIZE,
    parameter W_DEPTH    = 2 * SIZE
) (
    input  logic clk,
    input  logic rst_n,

    input  logic                         i_b_vld,
    output logic                         o_b_rdy,
    input  logic [ADDR_WIDTH-1:0]        i_b_addr,

    input  logic                         i_ac_vld,
    output logic                         o_ac_rdy,
    input  logic [ADDR_WIDTH-1:0]        i_a_addr,
    input  logic [ADDR_WIDTH-1:0]        i_c_addr,

    output logic                         o_done_vld,
    input  logic                         i_done_rdy,

    output logic [SIZE-1:0][A_WIDTH-1:0] o_a,
    output logic                         o_we,
    output logic                         o_vld,
    input  logic                         i_rdy,

    input  logic [SIZE-1:0][C_WIDTH-1:0] i_c,
    input  logic                         i_vld,
    output logic                         o_rdy,

    output logic [ID_WIDTH-1:0]          m_axi_arid,
    output logic [ADDR_WIDTH-1:0]        m_axi_araddr,
    output logic [7:0]                   m_axi_arlen,
    output logic [2:0]                   m_axi_arsize,
    output logic [1:0]                   m_axi_arburst,
    output logic                         m_axi_arvalid,
    input  logic                         m_axi_arready,

    input  logic [ID_WIDTH-1:0]          m_axi_rid,
    input  logic [DATA_WIDTH-1:0]        m_axi_rdata,
    input  logic                         m_axi_rlast,
    input  logic                         m_axi_rvalid,
    output logic                         m_axi_rready,

    output logic [ID_WIDTH-1:0]          m_axi_awid,
    output logic [ADDR_WIDTH-1:0]        m_axi_awaddr,
    output logic [7:0]                   m_axi_awlen,
    output logic [2:0]                   m_axi_awsize,
    output logic [1:0]                   m_axi_awburst,
    output logic                         m_axi_awvalid,
    input  logic                         m_axi_awready,

    output logic [DATA_WIDTH-1:0]        m_axi_wdata,
    output logic [DATA_WIDTH/8-1:0]      m_axi_wstrb,
    output logic                         m_axi_wlast,
    output logic                         m_axi_wvalid,
    input  logic                         m_axi_wready,

    input  logic [ID_WIDTH-1:0]          m_axi_bid,
    input  logic                         m_axi_bvalid,
    output logic                         m_axi_bready
);

localparam AXI_SIZE    = $clog2(DATA_WIDTH / 8);
localparam R_CNT_WIDTH = $clog2(R_DEPTH + 1);
localparam IDX_WIDTH   = SIZE > 1 ? $clog2(SIZE) : 1;
localparam BEAT_WIDTH  = $clog2(SIZE * SIZE);

typedef enum logic [1:0] {
    RD_IDLE,
    RD_ADDR,
    RD_DATA
} rd_state_t;

typedef enum logic [1:0] {
    WR_IDLE,
    WR_BUSY,
    WR_RESP,
    WR_DONE
} wr_state_t;

rd_state_t                rd_state_ff;
rd_state_t                rd_state_next;
wr_state_t                wr_state_ff;
wr_state_t                wr_state_next;

logic                     cmd_b_fire;
logic                     cmd_ac_fire;
logic                     rd_fire;
logic                     rd_space;
logic                     ar_fire;
logic                     r_fire;
logic                     r_pop;
logic                     aw_fire;
logic                     w_fire;
logic                     w_last_fire;
logic                     resp_fire;
logic                     c_push;
logic                     idx_last;
logic                     beat_last;

logic [R_CNT_WIDTH-1:0]   rd_credit_ff;
logic [ADDR_WIDTH-1:0]    araddr_ff;
logic                     we_ff;
logic [ADDR_WIDTH-1:0]    awaddr_ff;
logic                     aw_pend_ff;
logic                     w_pend_ff;
logic [IDX_WIDTH-1:0]     idx_ff;
logic [BEAT_WIDTH-1:0]    beat_ff;

logic                     rfifo_wr_vld;
logic                     rfifo_wr_rdy;

logic                     wfifo_wr_rdy;
logic                     wfifo_rd_vld;
logic                     wfifo_rd_rdy;

assign cmd_b_fire  = i_b_vld && o_b_rdy;
assign cmd_ac_fire = i_ac_vld && o_ac_rdy;
assign rd_fire     = cmd_b_fire || cmd_ac_fire;
assign rd_space    = rd_credit_ff >= R_CNT_WIDTH'(SIZE);

assign o_b_rdy  = rd_state_ff == RD_IDLE && rd_space;
assign o_ac_rdy = rd_state_ff == RD_IDLE && rd_space && wr_state_ff == WR_IDLE && !i_b_vld;

assign ar_fire = m_axi_arvalid && m_axi_arready;
assign r_fire  = m_axi_rvalid && m_axi_rready;
assign r_pop   = o_vld && i_rdy;

assign m_axi_arid    = '0;
assign m_axi_araddr  = araddr_ff;
assign m_axi_arlen   = 8'(SIZE - 1);
assign m_axi_arsize  = 3'(AXI_SIZE);
assign m_axi_arburst = 2'b01;
assign m_axi_arvalid = rd_state_ff == RD_ADDR;
assign m_axi_rready  = rd_state_ff == RD_DATA && rfifo_wr_rdy;

assign rfifo_wr_vld = rd_state_ff == RD_DATA && m_axi_rvalid;

always_comb begin
    case (rd_state_ff)
        RD_IDLE: rd_state_next = rd_fire               ? RD_ADDR : RD_IDLE;
        RD_ADDR: rd_state_next = ar_fire               ? RD_DATA : RD_ADDR;
        RD_DATA: rd_state_next = r_fire && m_axi_rlast ? RD_IDLE : RD_DATA;
        default: rd_state_next = RD_IDLE;
    endcase
end

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        rd_state_ff <= RD_IDLE;
    else
        rd_state_ff <= rd_state_next;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        rd_credit_ff <= R_CNT_WIDTH'(R_DEPTH);
    else
        rd_credit_ff <= rd_credit_ff + r_pop - (rd_fire ? R_CNT_WIDTH'(SIZE) : '0);

always_ff @(posedge clk)
    araddr_ff <= rd_fire ? (cmd_b_fire ? i_b_addr : i_a_addr) : araddr_ff;

always_ff @(posedge clk)
    we_ff <= rd_fire ? cmd_b_fire : we_ff;

generic_fifo #(
    .DATA_WIDTH (DATA_WIDTH + 1),
    .DEPTH      (R_DEPTH       )
) u_rd_fifo (
    .clk       (clk                 ),
    .rst_n     (rst_n               ),

    .i_wr_data ({we_ff, m_axi_rdata}),
    .i_wr_vld  (rfifo_wr_vld        ),
    .o_wr_rdy  (rfifo_wr_rdy        ),

    .o_rd_data ({o_we, o_a}         ),
    .o_rd_vld  (o_vld               ),
    .i_rd_rdy  (i_rdy               )
);

assign aw_fire     = m_axi_awvalid && m_axi_awready;
assign w_fire      = m_axi_wvalid && m_axi_wready;
assign w_last_fire = w_fire && m_axi_wlast;
assign resp_fire   = m_axi_bvalid && m_axi_bready;

assign m_axi_awid    = '0;
assign m_axi_awaddr  = awaddr_ff;
assign m_axi_awlen   = 8'(SIZE * SIZE - 1);
assign m_axi_awsize  = 3'(AXI_SIZE);
assign m_axi_awburst = 2'b01;
assign m_axi_awvalid = aw_pend_ff;

assign m_axi_wstrb  = '1;
assign m_axi_wvalid = wfifo_rd_vld && w_pend_ff;
assign wfifo_rd_rdy = m_axi_wready && w_pend_ff;

assign m_axi_bready = wr_state_ff == WR_RESP;
assign o_done_vld   = wr_state_ff == WR_DONE;

always_comb begin
    case (wr_state_ff)
        WR_IDLE: wr_state_next = cmd_ac_fire               ? WR_BUSY : WR_IDLE;
        WR_BUSY: wr_state_next = !aw_pend_ff && !w_pend_ff ? WR_RESP : WR_BUSY;
        WR_RESP: wr_state_next = resp_fire                 ? WR_DONE : WR_RESP;
        WR_DONE: wr_state_next = i_done_rdy                ? WR_IDLE : WR_DONE;
    endcase
end

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        wr_state_ff <= WR_IDLE;
    else
        wr_state_ff <= wr_state_next;

always_ff @(posedge clk)
    awaddr_ff <= cmd_ac_fire ? i_c_addr : awaddr_ff;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        aw_pend_ff <= 1'b0;
    else
        aw_pend_ff <= cmd_ac_fire || aw_pend_ff && !aw_fire;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        w_pend_ff <= 1'b0;
    else
        w_pend_ff <= cmd_ac_fire || w_pend_ff && !w_last_fire;

assign idx_last  = idx_ff == IDX_WIDTH'(SIZE - 1);
assign beat_last = beat_ff == BEAT_WIDTH'(SIZE * SIZE - 1);
assign c_push    = i_vld && wfifo_wr_rdy;
assign o_rdy     = wfifo_wr_rdy && idx_last;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        idx_ff <= '0;
    else
        idx_ff <= c_push ? (idx_last ? '0 : idx_ff + 1) : idx_ff;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        beat_ff <= '0;
    else
        beat_ff <= c_push ? (beat_last ? '0 : beat_ff + 1) : beat_ff;

generic_fifo #(
    .DATA_WIDTH (DATA_WIDTH + 1),
    .DEPTH      (W_DEPTH       )
) u_wr_fifo (
    .clk       (clk                                 ),
    .rst_n     (rst_n                               ),

    .i_wr_data ({beat_last, DATA_WIDTH'(i_c[idx_ff])}),
    .i_wr_vld  (i_vld                               ),
    .o_wr_rdy  (wfifo_wr_rdy                        ),

    .o_rd_data ({m_axi_wlast, m_axi_wdata}          ),
    .o_rd_vld  (wfifo_rd_vld                        ),
    .i_rd_rdy  (wfifo_rd_rdy                        )
);

endmodule
