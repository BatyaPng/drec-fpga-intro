module axis_fifo #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 3
) (
    input  logic clk,
    input  logic rst_n,

    input  logic                  s_axis_tvalid,
    output logic                  s_axis_tready,
    input  logic [DATA_WIDTH-1:0] s_axis_tdata,

    output logic                  m_axis_tvalid,
    input  logic                  m_axis_tready,
    output logic [DATA_WIDTH-1:0] m_axis_tdata
);

localparam DEPTH = 2**ADDR_WIDTH;

logic [DATA_WIDTH-1:0] mem [DEPTH];

logic [ADDR_WIDTH:0]   wr_ptr_ff;
logic [ADDR_WIDTH:0]   rd_ptr_ff;
logic [ADDR_WIDTH-1:0] wr_addr;
logic [ADDR_WIDTH-1:0] rd_addr;

logic                  full;
logic                  empty;
logic                  wr_en;
logic                  rd_en;

assign wr_addr = wr_ptr_ff[ADDR_WIDTH-1:0];
assign rd_addr = rd_ptr_ff[ADDR_WIDTH-1:0];

assign full  = wr_addr == rd_addr && wr_ptr_ff[ADDR_WIDTH] != rd_ptr_ff[ADDR_WIDTH];
assign empty = wr_ptr_ff == rd_ptr_ff;

assign wr_en = s_axis_tvalid && s_axis_tready;
assign rd_en = m_axis_tvalid && m_axis_tready;

assign s_axis_tready = !full;
assign m_axis_tvalid = !empty;
assign m_axis_tdata  = mem[rd_addr];

always_ff @(posedge clk)
    if (wr_en)
        mem[wr_addr] <= s_axis_tdata;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        wr_ptr_ff <= '0;
    else
        wr_ptr_ff <= wr_en ? wr_ptr_ff + 1 : wr_ptr_ff;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        rd_ptr_ff <= '0;
    else
        rd_ptr_ff <= rd_en ? rd_ptr_ff + 1 : rd_ptr_ff;

endmodule
