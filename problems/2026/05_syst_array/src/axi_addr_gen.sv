module axi_addr_gen #(
    parameter SIZE       = 4,
    parameter A_WIDTH    = 16,
    parameter C_WIDTH    = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter DATA_WIDTH = 2 * SIZE * A_WIDTH,
    parameter ADDR_WIDTH = 32,
    parameter ID_WIDTH   = 4,
    parameter R_DEPTH    = 2 * SIZE,
    parameter W_DEPTH    = 2 * SIZE,
    parameter CMD_DEPTH  = 8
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
localparam C_MEM_WIDTH = 64;
localparam R_ROWS      = DATA_WIDTH / (SIZE * A_WIDTH);
localparam R_LEN       = SIZE / R_ROWS;
localparam W_ROW_LEN   = SIZE * C_MEM_WIDTH / DATA_WIDTH;
localparam W_LEN       = SIZE * W_ROW_LEN;

localparam R_CNT_WIDTH = $clog2(R_DEPTH + 1);
localparam CMD_WIDTH   = $clog2(CMD_DEPTH + 1);
localparam ROW_IDX_W   = R_ROWS > 1 ? $clog2(R_ROWS) : 1;
localparam IDX_WIDTH   = W_ROW_LEN > 1 ? $clog2(W_ROW_LEN) : 1;
localparam LEN_WIDTH   = $clog2(W_LEN);

typedef enum logic [1:0] {
    WR_IDLE,
    WR_WAIT,
    WR_WAIT_A,
    WR_WAIT_D
} wr_state_t;

wr_state_t                wr_state_ff;
wr_state_t                wr_state_next;

logic                     cmd_b_fire;
logic                     cmd_ac_fire;
logic                     rd_fire;
logic                     rd_space;
logic                     r_pop;
logic                     arvalid_ff;
logic [ADDR_WIDTH-1:0]    araddr_ff;
logic [R_CNT_WIDTH-1:0]   rd_credit_ff;

logic                     tag_rdy;
logic                     tag_vld;
logic                     tag_we;
logic                     tag_pop;
logic                     rfifo_wr_vld;
logic                     rfifo_wr_rdy;
logic                     rfifo_rd_rdy;
logic [ROW_IDX_W-1:0]     row_ff;
logic [R_ROWS-1:0][SIZE-1:0][A_WIDTH-1:0] r_data;

logic                     addr_rdy;
logic                     addr_vld;
logic                     addr_pop;
logic                     aw_fire;
logic                     w_last_fire;
logic                     resp_fire;
logic                     done_fire;
logic [CMD_WIDTH-1:0]     ac_credit_ff;
logic [CMD_WIDTH-1:0]     done_cnt_ff;

logic                     c_push;
logic                     idx_last;
logic                     len_last;
logic [IDX_WIDTH-1:0]     idx_ff;
logic [LEN_WIDTH-1:0]     len_ff;
logic                     wfifo_wr_rdy;
logic                     wfifo_rd_vld;
logic                     wfifo_rd_rdy;
logic [SIZE-1:0][C_MEM_WIDTH-1:0] c_row;
logic [W_ROW_LEN-1:0][DATA_WIDTH-1:0] w_data;

assign rd_space = rd_credit_ff >= R_CNT_WIDTH'(R_LEN);
assign o_b_rdy  = (!arvalid_ff || m_axi_arready) && rd_space && tag_rdy;
assign o_ac_rdy = o_b_rdy && !i_b_vld && addr_rdy && ac_credit_ff != '0;

assign cmd_b_fire  = i_b_vld && o_b_rdy;
assign cmd_ac_fire = i_ac_vld && o_ac_rdy;
assign rd_fire     = cmd_b_fire || cmd_ac_fire;
assign r_pop       = o_vld && rfifo_rd_rdy;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        rd_credit_ff <= R_CNT_WIDTH'(R_DEPTH);
    else
        rd_credit_ff <= rd_credit_ff + r_pop - (rd_fire ? R_CNT_WIDTH'(R_LEN) : '0);

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        arvalid_ff <= 1'b0;
    else
        arvalid_ff <= rd_fire || (arvalid_ff && !m_axi_arready);

always_ff @(posedge clk)
    if (rd_fire)
        araddr_ff <= cmd_b_fire ? i_b_addr : i_a_addr;

assign m_axi_arid    = '0;
assign m_axi_araddr  = araddr_ff;
assign m_axi_arlen   = R_LEN[7:0] - 1'b1;
assign m_axi_arsize  = AXI_SIZE[2:0];
assign m_axi_arburst = 2'b01;
assign m_axi_arvalid = arvalid_ff;

assign rfifo_wr_vld = tag_vld && m_axi_rvalid;
assign m_axi_rready = tag_vld && rfifo_wr_rdy;
assign tag_pop      = m_axi_rvalid && m_axi_rready && m_axi_rlast;

generic_fifo #(
    .DATA_WIDTH (1        ),
    .DEPTH      (CMD_DEPTH)
) u_tag_fifo (
    .clk       (clk       ),
    .rst_n     (rst_n     ),

    .i_wr_data (cmd_b_fire),
    .i_wr_vld  (rd_fire   ),
    .o_wr_rdy  (tag_rdy   ),

    .o_rd_data (tag_we    ),
    .o_rd_vld  (tag_vld   ),
    .i_rd_rdy  (tag_pop   )
);

generic_fifo #(
    .DATA_WIDTH (DATA_WIDTH + 1),
    .DEPTH      (R_DEPTH       )
) u_rd_fifo (
    .clk       (clk                  ),
    .rst_n     (rst_n                ),

    .i_wr_data ({tag_we, m_axi_rdata}),
    .i_wr_vld  (rfifo_wr_vld         ),
    .o_wr_rdy  (rfifo_wr_rdy         ),

    .o_rd_data ({o_we, r_data}       ),
    .o_rd_vld  (o_vld                ),
    .i_rd_rdy  (rfifo_rd_rdy         )
);

assign o_a          = r_data[row_ff];
assign rfifo_rd_rdy = i_rdy && row_ff == R_ROWS[ROW_IDX_W-1:0] - 1'b1;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        row_ff <= '0;
    else if (o_vld && i_rdy)
        row_ff <= r_pop ? '0 : row_ff + 1;

generic_fifo #(
    .DATA_WIDTH (ADDR_WIDTH),
    .DEPTH      (CMD_DEPTH )
) u_addr_fifo (
    .clk       (clk         ),
    .rst_n     (rst_n       ),

    .i_wr_data (i_c_addr    ),
    .i_wr_vld  (cmd_ac_fire ),
    .o_wr_rdy  (addr_rdy    ),

    .o_rd_data (m_axi_awaddr),
    .o_rd_vld  (addr_vld    ),
    .i_rd_rdy  (addr_pop    )
);

assign m_axi_awid    = '0;
assign m_axi_awlen   = W_LEN[7:0] - 1'b1;
assign m_axi_awsize  = AXI_SIZE[2:0];
assign m_axi_awburst = 2'b01;
assign m_axi_awvalid = addr_vld && wr_state_ff != WR_WAIT_D;

assign m_axi_wstrb  = '1;
assign m_axi_wvalid = wfifo_rd_vld && addr_vld && wr_state_ff != WR_WAIT_A;
assign wfifo_rd_rdy = m_axi_wready && addr_vld && wr_state_ff != WR_WAIT_A;

assign aw_fire     = m_axi_awvalid && m_axi_awready;
assign w_last_fire = m_axi_wvalid && m_axi_wready && m_axi_wlast;
assign addr_pop    = addr_vld && wr_state_next == WR_IDLE;

always_comb begin
    case (wr_state_ff)
        WR_IDLE, WR_WAIT: begin
            if (!addr_vld || (aw_fire && w_last_fire))
                wr_state_next = WR_IDLE;
            else if (aw_fire)
                wr_state_next = WR_WAIT_D;
            else if (w_last_fire)
                wr_state_next = WR_WAIT_A;
            else
                wr_state_next = WR_WAIT;
        end
        WR_WAIT_A: wr_state_next = aw_fire     ? WR_IDLE : WR_WAIT_A;
        WR_WAIT_D: wr_state_next = w_last_fire ? WR_IDLE : WR_WAIT_D;
    endcase
end

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        wr_state_ff <= WR_IDLE;
    else
        wr_state_ff <= wr_state_next;

assign m_axi_bready = 1'b1;
assign resp_fire    = m_axi_bvalid && m_axi_bready;
assign o_done_vld   = done_cnt_ff != '0;
assign done_fire    = o_done_vld && i_done_rdy;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        ac_credit_ff <= CMD_WIDTH'(CMD_DEPTH);
    else
        ac_credit_ff <= ac_credit_ff + done_fire - cmd_ac_fire;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        done_cnt_ff <= '0;
    else
        done_cnt_ff <= done_cnt_ff + resp_fire - done_fire;

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_w_data
        assign c_row[i] = C_MEM_WIDTH'(i_c[i]);
    end
endgenerate

assign w_data    = c_row;
assign idx_last  = idx_ff == W_ROW_LEN[IDX_WIDTH-1:0] - 1'b1;
assign len_last  = len_ff == W_LEN[LEN_WIDTH-1:0] - 1'b1;
assign c_push    = i_vld && wfifo_wr_rdy;
assign o_rdy     = wfifo_wr_rdy && idx_last;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        idx_ff <= '0;
    else
        idx_ff <= c_push ? (idx_last ? '0 : idx_ff + 1) : idx_ff;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        len_ff <= '0;
    else
        len_ff <= c_push ? (len_last ? '0 : len_ff + 1) : len_ff;

generic_fifo #(
    .DATA_WIDTH (DATA_WIDTH + 1),
    .DEPTH      (W_DEPTH       )
) u_wr_fifo (
    .clk       (clk                        ),
    .rst_n     (rst_n                      ),

    .i_wr_data ({len_last, w_data[idx_ff]} ),
    .i_wr_vld  (i_vld                      ),
    .o_wr_rdy  (wfifo_wr_rdy               ),

    .o_rd_data ({m_axi_wlast, m_axi_wdata} ),
    .o_rd_vld  (wfifo_rd_vld               ),
    .i_rd_rdy  (wfifo_rd_rdy               )
);

endmodule
