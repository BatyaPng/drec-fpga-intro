module sa_ctrl #(
    parameter ADDR_WIDTH = 32
) (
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

logic cmd_idle;

assign o_b_vld    = hwif_out.Cmd.LoadB.value;
assign o_ac_vld   = hwif_out.Cmd.RunAC.value;
assign o_b_addr   = hwif_out.BAddr.Addr.value;
assign o_a_addr   = hwif_out.AAddr.Addr.value;
assign o_c_addr   = hwif_out.CAddr.Addr.value;
assign o_done_rdy = !hwif_out.Stat.Done.value;

assign cmd_idle = !o_b_vld && !o_ac_vld;

assign hwif_in.Cmd.LoadB.swwe  = cmd_idle;
assign hwif_in.Cmd.LoadB.hwclr = o_b_vld && i_b_rdy;
assign hwif_in.Cmd.RunAC.swwe  = cmd_idle;
assign hwif_in.Cmd.RunAC.hwclr = o_ac_vld && i_ac_rdy;
assign hwif_in.Stat.Done.hwset = i_done_vld && o_done_rdy;

endmodule
