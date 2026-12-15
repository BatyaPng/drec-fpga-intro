module sa_ctrl #(
    parameter ADDR_WIDTH = 32
) (
    input  logic                  clk,
    input  logic                  rst_n,
    output logic                  o_wr_rdy,

    input  sa_regs_pkg::SA__out_t hwif_out,
    output sa_regs_pkg::SA__in_t  hwif_in,

    output logic                  o_b_vld,
    input  logic                  i_b_rdy,
    output logic [ADDR_WIDTH-1:0] o_b_addr,

    output logic                  o_ac_vld,
    input  logic                  i_ac_rdy,
    output logic [ADDR_WIDTH-1:0] o_a_addr,
    output logic [ADDR_WIDTH-1:0] o_c_addr,

    input  logic                  i_done_vld,
    output logic                  o_done_rdy
);

localparam CMD_DEPTH      = 8;
localparam CNT_WIDTH      = $clog2(CMD_DEPTH + 1);
localparam AXIL_WR_STAGES = 2;

typedef struct packed {
    logic                  load_b;
    logic                  run_ac;
    logic [ADDR_WIDTH-1:0] b_addr;
    logic [ADDR_WIDTH-1:0] a_addr;
    logic [ADDR_WIDTH-1:0] c_addr;
} cmd_t;

cmd_t                 cmd;
cmd_t                 cmd_data;
logic                 push_vld;
logic                 push_rdy;
logic                 push_fire;
logic                 cmd_vld;
logic                 cmd_pop;
logic                 b_fire;
logic                 ac_fire;
logic                 b_sent_ff;
logic [CNT_WIDTH-1:0] cmd_cnt_ff;
logic                 done_ff;
logic                 done_ack;
logic                 done_fire;
logic [31:0]          done_cnt_ff;

assign cmd.load_b = hwif_out.Cmd.LoadB.value;
assign cmd.run_ac = hwif_out.Cmd.RunAC.value;
assign cmd.b_addr = hwif_out.BAddr.Addr.value;
assign cmd.a_addr = hwif_out.AAddr.Addr.value;
assign cmd.c_addr = hwif_out.CAddr.Addr.value;

assign push_vld  = cmd.load_b || cmd.run_ac;
assign push_fire = push_vld && push_rdy;
assign o_wr_rdy  = cmd_cnt_ff < CNT_WIDTH'(CMD_DEPTH - AXIL_WR_STAGES);

assign hwif_in.Cmd.LoadB.swwe  = !push_vld;
assign hwif_in.Cmd.LoadB.hwclr = push_fire;
assign hwif_in.Cmd.RunAC.swwe  = !push_vld;
assign hwif_in.Cmd.RunAC.hwclr = push_fire;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        cmd_cnt_ff <= '0;
    else
        cmd_cnt_ff <= cmd_cnt_ff + push_fire - cmd_pop;

generic_fifo #(
    .DATA_WIDTH ($bits(cmd_t)),
    .DEPTH      (CMD_DEPTH   )
) u_cmd_fifo (
    .clk       (clk     ),
    .rst_n     (rst_n   ),

    .i_wr_data (cmd     ),
    .i_wr_vld  (push_vld),
    .o_wr_rdy  (push_rdy),

    .o_rd_data (cmd_data),
    .o_rd_vld  (cmd_vld ),
    .i_rd_rdy  (cmd_pop )
);

assign o_b_vld  = cmd_vld && cmd_data.load_b && !b_sent_ff;
assign o_ac_vld = cmd_vld && cmd_data.run_ac && !o_b_vld;
assign o_b_addr = cmd_data.b_addr;
assign o_a_addr = cmd_data.a_addr;
assign o_c_addr = cmd_data.c_addr;

assign b_fire  = o_b_vld && i_b_rdy;
assign ac_fire = o_ac_vld && i_ac_rdy;
assign cmd_pop = ac_fire || (b_fire && !cmd_data.run_ac);

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        b_sent_ff <= 1'b0;
    else if (cmd_pop)
        b_sent_ff <= 1'b0;
    else if (b_fire)
        b_sent_ff <= 1'b1;

assign o_done_rdy = !(&done_cnt_ff);
assign done_fire  = i_done_vld && o_done_rdy;
assign done_ack   = done_ff && !hwif_out.Stat.Done.value;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        done_ff <= 1'b0;
    else
        done_ff <= hwif_out.Stat.Done.value;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        done_cnt_ff <= '0;
    else
        done_cnt_ff <= done_cnt_ff + done_fire - done_ack;

assign hwif_in.Stat.Done.hwset = done_cnt_ff != '0 && !done_ff;

endmodule
