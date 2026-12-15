module sa_axi #(
    parameter SIZE       = 4,
    parameter A_WIDTH    = 16,
    parameter C_WIDTH    = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter DATA_WIDTH = 2 * SIZE * A_WIDTH,
    parameter ADDR_WIDTH = 32,
    parameter ID_WIDTH   = 4
) (
    input  logic clk,
    input  logic rst_n,

    input  logic                    i_b_vld,
    output logic                    o_b_rdy,
    input  logic [ADDR_WIDTH-1:0]   i_b_addr,

    input  logic                    i_ac_vld,
    output logic                    o_ac_rdy,
    input  logic [ADDR_WIDTH-1:0]   i_a_addr,
    input  logic [ADDR_WIDTH-1:0]   i_c_addr,

    output logic                    o_done_vld,
    input  logic                    i_done_rdy,

    output logic [ID_WIDTH-1:0]     m_axi_arid,
    output logic [ADDR_WIDTH-1:0]   m_axi_araddr,
    output logic [7:0]              m_axi_arlen,
    output logic [2:0]              m_axi_arsize,
    output logic [1:0]              m_axi_arburst,
    output logic                    m_axi_arvalid,
    input  logic                    m_axi_arready,

    input  logic [ID_WIDTH-1:0]     m_axi_rid,
    input  logic [DATA_WIDTH-1:0]   m_axi_rdata,
    input  logic                    m_axi_rlast,
    input  logic                    m_axi_rvalid,
    output logic                    m_axi_rready,

    output logic [ID_WIDTH-1:0]     m_axi_awid,
    output logic [ADDR_WIDTH-1:0]   m_axi_awaddr,
    output logic [7:0]              m_axi_awlen,
    output logic [2:0]              m_axi_awsize,
    output logic [1:0]              m_axi_awburst,
    output logic                    m_axi_awvalid,
    input  logic                    m_axi_awready,

    output logic [DATA_WIDTH-1:0]   m_axi_wdata,
    output logic [DATA_WIDTH/8-1:0] m_axi_wstrb,
    output logic                    m_axi_wlast,
    output logic                    m_axi_wvalid,
    input  logic                    m_axi_wready,

    input  logic [ID_WIDTH-1:0]     m_axi_bid,
    input  logic                    m_axi_bvalid,
    output logic                    m_axi_bready
);

logic [SIZE-1:0][A_WIDTH-1:0] sa_a;
logic                         sa_we;
logic                         sa_vld;
logic                         sa_rdy;

logic [SIZE-1:0][C_WIDTH-1:0] sa_c;
logic                         sa_c_vld;
logic                         sa_c_rdy;

axi_addr_gen #(
    .SIZE       (SIZE      ),
    .A_WIDTH    (A_WIDTH   ),
    .C_WIDTH    (C_WIDTH   ),
    .DATA_WIDTH (DATA_WIDTH),
    .ADDR_WIDTH (ADDR_WIDTH),
    .ID_WIDTH   (ID_WIDTH  )
) u_agen (
    .clk           (clk          ),
    .rst_n         (rst_n        ),

    .i_b_vld       (i_b_vld      ),
    .o_b_rdy       (o_b_rdy      ),
    .i_b_addr      (i_b_addr     ),

    .i_ac_vld      (i_ac_vld     ),
    .o_ac_rdy      (o_ac_rdy     ),
    .i_a_addr      (i_a_addr     ),
    .i_c_addr      (i_c_addr     ),

    .o_done_vld    (o_done_vld   ),
    .i_done_rdy    (i_done_rdy   ),

    .o_a           (sa_a         ),
    .o_we          (sa_we        ),
    .o_vld         (sa_vld       ),
    .i_rdy         (sa_rdy       ),

    .i_c           (sa_c         ),
    .i_vld         (sa_c_vld     ),
    .o_rdy         (sa_c_rdy     ),

    .m_axi_arid    (m_axi_arid   ),
    .m_axi_araddr  (m_axi_araddr ),
    .m_axi_arlen   (m_axi_arlen  ),
    .m_axi_arsize  (m_axi_arsize ),
    .m_axi_arburst (m_axi_arburst),
    .m_axi_arvalid (m_axi_arvalid),
    .m_axi_arready (m_axi_arready),

    .m_axi_rid     (m_axi_rid    ),
    .m_axi_rdata   (m_axi_rdata  ),
    .m_axi_rlast   (m_axi_rlast  ),
    .m_axi_rvalid  (m_axi_rvalid ),
    .m_axi_rready  (m_axi_rready ),

    .m_axi_awid    (m_axi_awid   ),
    .m_axi_awaddr  (m_axi_awaddr ),
    .m_axi_awlen   (m_axi_awlen  ),
    .m_axi_awsize  (m_axi_awsize ),
    .m_axi_awburst (m_axi_awburst),
    .m_axi_awvalid (m_axi_awvalid),
    .m_axi_awready (m_axi_awready),

    .m_axi_wdata   (m_axi_wdata  ),
    .m_axi_wstrb   (m_axi_wstrb  ),
    .m_axi_wlast   (m_axi_wlast  ),
    .m_axi_wvalid  (m_axi_wvalid ),
    .m_axi_wready  (m_axi_wready ),

    .m_axi_bid     (m_axi_bid    ),
    .m_axi_bvalid  (m_axi_bvalid ),
    .m_axi_bready  (m_axi_bready )
);

sa_pipe #(
    .SIZE    (SIZE   ),
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH)
) u_sa_pipe (
    .clk   (clk     ),
    .rst_n (rst_n   ),

    .i_a   (sa_a    ),
    .i_we  (sa_we   ),
    .i_vld (sa_vld  ),
    .o_rdy (sa_rdy  ),

    .o_c   (sa_c    ),
    .o_vld (sa_c_vld),
    .i_rdy (sa_c_rdy)
);

endmodule
