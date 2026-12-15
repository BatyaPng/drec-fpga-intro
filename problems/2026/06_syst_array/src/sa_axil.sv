module sa_axil #(
    parameter SIZE            = 4,
    parameter A_WIDTH         = 16,
    parameter C_WIDTH         = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter DATA_WIDTH      = SIZE * 64,
    parameter ADDR_WIDTH      = 32,
    parameter ID_WIDTH        = 4,
    parameter AXIL_ADDR_WIDTH = sa_regs_pkg::SA_REGS_MIN_ADDR_WIDTH
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [AXIL_ADDR_WIDTH-1:0] s_axil_awaddr,
    input  logic [2:0]                 s_axil_awprot,
    input  logic                       s_axil_awvalid,
    output logic                       s_axil_awready,

    input  logic [31:0]                s_axil_wdata,
    input  logic [3:0]                 s_axil_wstrb,
    input  logic                       s_axil_wvalid,
    output logic                       s_axil_wready,

    output logic [1:0]                 s_axil_bresp,
    output logic                       s_axil_bvalid,
    input  logic                       s_axil_bready,

    input  logic [AXIL_ADDR_WIDTH-1:0] s_axil_araddr,
    input  logic [2:0]                 s_axil_arprot,
    input  logic                       s_axil_arvalid,
    output logic                       s_axil_arready,

    output logic [31:0]                s_axil_rdata,
    output logic [1:0]                 s_axil_rresp,
    output logic                       s_axil_rvalid,
    input  logic                       s_axil_rready,

    output logic [ID_WIDTH-1:0]        m_axi_arid,
    output logic [ADDR_WIDTH-1:0]      m_axi_araddr,
    output logic [7:0]                 m_axi_arlen,
    output logic [2:0]                 m_axi_arsize,
    output logic [1:0]                 m_axi_arburst,
    output logic                       m_axi_arvalid,
    input  logic                       m_axi_arready,

    input  logic [ID_WIDTH-1:0]        m_axi_rid,
    input  logic [DATA_WIDTH-1:0]      m_axi_rdata,
    input  logic                       m_axi_rlast,
    input  logic                       m_axi_rvalid,
    output logic                       m_axi_rready,

    output logic [ID_WIDTH-1:0]        m_axi_awid,
    output logic [ADDR_WIDTH-1:0]      m_axi_awaddr,
    output logic [7:0]                 m_axi_awlen,
    output logic [2:0]                 m_axi_awsize,
    output logic [1:0]                 m_axi_awburst,
    output logic                       m_axi_awvalid,
    input  logic                       m_axi_awready,

    output logic [DATA_WIDTH-1:0]      m_axi_wdata,
    output logic [DATA_WIDTH/8-1:0]    m_axi_wstrb,
    output logic                       m_axi_wlast,
    output logic                       m_axi_wvalid,
    input  logic                       m_axi_wready,

    input  logic [ID_WIDTH-1:0]        m_axi_bid,
    input  logic                       m_axi_bvalid,
    output logic                       m_axi_bready
);

sa_regs_pkg::SA__in_t  hwif_in;
sa_regs_pkg::SA__out_t hwif_out;

logic                  wr_rdy;
logic                  aw_en;
logic                  aw_hold_ff;
logic                  regs_awvalid;
logic                  regs_awready;

logic                  b_vld;
logic                  b_rdy;
logic [ADDR_WIDTH-1:0] b_addr;

logic                  ac_vld;
logic                  ac_rdy;
logic [ADDR_WIDTH-1:0] a_addr;
logic [ADDR_WIDTH-1:0] c_addr;

logic                  done_vld;
logic                  done_rdy;

assign aw_en          = wr_rdy || aw_hold_ff;
assign regs_awvalid   = s_axil_awvalid && aw_en;
assign s_axil_awready = regs_awready && aw_en;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        aw_hold_ff <= 1'b0;
    else
        aw_hold_ff <= regs_awvalid && !regs_awready;

sa_regs u_sa_regs (
    .clk            (clk           ),
    .arst_n         (rst_n         ),

    .s_axil_awaddr  (s_axil_awaddr ),
    .s_axil_awprot  (s_axil_awprot ),
    .s_axil_awvalid (regs_awvalid  ),
    .s_axil_awready (regs_awready  ),

    .s_axil_wdata   (s_axil_wdata  ),
    .s_axil_wstrb   (s_axil_wstrb  ),
    .s_axil_wvalid  (s_axil_wvalid ),
    .s_axil_wready  (s_axil_wready ),

    .s_axil_bresp   (s_axil_bresp  ),
    .s_axil_bvalid  (s_axil_bvalid ),
    .s_axil_bready  (s_axil_bready ),

    .s_axil_araddr  (s_axil_araddr ),
    .s_axil_arprot  (s_axil_arprot ),
    .s_axil_arvalid (s_axil_arvalid),
    .s_axil_arready (s_axil_arready),

    .s_axil_rdata   (s_axil_rdata  ),
    .s_axil_rresp   (s_axil_rresp  ),
    .s_axil_rvalid  (s_axil_rvalid ),
    .s_axil_rready  (s_axil_rready ),

    .hwif_in        (hwif_in       ),
    .hwif_out       (hwif_out      )
);

sa_ctrl #(
    .ADDR_WIDTH (ADDR_WIDTH)
) u_sa_ctrl (
    .clk        (clk     ),
    .rst_n      (rst_n   ),
    .o_wr_rdy   (wr_rdy  ),

    .hwif_out   (hwif_out),
    .hwif_in    (hwif_in ),

    .o_b_vld    (b_vld   ),
    .i_b_rdy    (b_rdy   ),
    .o_b_addr   (b_addr  ),

    .o_ac_vld   (ac_vld  ),
    .i_ac_rdy   (ac_rdy  ),
    .o_a_addr   (a_addr  ),
    .o_c_addr   (c_addr  ),

    .i_done_vld (done_vld),
    .o_done_rdy (done_rdy)
);

sa_axi #(
    .SIZE       (SIZE      ),
    .A_WIDTH    (A_WIDTH   ),
    .C_WIDTH    (C_WIDTH   ),
    .DATA_WIDTH (DATA_WIDTH),
    .ADDR_WIDTH (ADDR_WIDTH),
    .ID_WIDTH   (ID_WIDTH  )
) u_sa_axi (
    .clk           (clk          ),
    .rst_n         (rst_n        ),

    .i_b_vld       (b_vld        ),
    .o_b_rdy       (b_rdy        ),
    .i_b_addr      (b_addr       ),

    .i_ac_vld      (ac_vld       ),
    .o_ac_rdy      (ac_rdy       ),
    .i_a_addr      (a_addr       ),
    .i_c_addr      (c_addr       ),

    .o_done_vld    (done_vld     ),
    .i_done_rdy    (done_rdy     ),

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

endmodule
