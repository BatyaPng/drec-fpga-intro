module sa_pipe_idle_we_fsm #(
    parameter SIZE = 4
) (
    input  logic clk,
    input  logic rst_n,

    input  logic i_we,
    input  logic i_a_vld,

    output logic o_we [SIZE]
);

localparam CNT_WIDTH = SIZE > 1 ? $clog2(SIZE) : 1;

typedef enum logic {
    WRITE,
    EXEC
} state_t;

state_t state_ff;
state_t state_next;

logic                 wr;
logic                 wr_last;
logic [CNT_WIDTH-1:0] wr_idx;
logic [CNT_WIDTH-1:0] cnt_ff;

assign wr      = i_we && i_a_vld;
assign wr_idx  = state_ff == EXEC ? '0 : cnt_ff;
assign wr_last = wr_idx == CNT_WIDTH'(SIZE - 1);

always_comb begin
    case (state_ff)
        WRITE: state_next = wr && wr_last  ? EXEC  : WRITE;
        EXEC:  state_next = wr && !wr_last ? WRITE : EXEC;
    endcase
end

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        state_ff <= EXEC;
    else
        state_ff <= state_next;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        cnt_ff <= '0;
    else
        cnt_ff <= wr ? wr_idx + 1 : cnt_ff;

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_col_we
        assign o_we[j] = wr && wr_idx == CNT_WIDTH'(SIZE - 1 - j);
    end
endgenerate

endmodule
