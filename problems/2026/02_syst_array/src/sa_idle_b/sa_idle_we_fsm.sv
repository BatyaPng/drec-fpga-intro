module sa_idle_we_fsm #(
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
logic                 cnt_last;
logic [CNT_WIDTH-1:0] cnt_ff;

logic                 col_we [SIZE][SIZE];

assign wr       = i_we & i_a_vld;
assign cnt_last = cnt_ff == CNT_WIDTH'(SIZE - 1);

always_comb begin
    state_next = state_ff;

    case (state_ff)
        WRITE: if (wr & cnt_last)  state_next = EXEC;
        EXEC:  if (wr & ~cnt_last) state_next = WRITE;
    endcase
end

always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n)
        state_ff <= WRITE;
    else
        state_ff <= state_next;
end

always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n)
        cnt_ff <= '0;
    else if (wr & cnt_last)
        cnt_ff <= '0;
    else if (wr)
        cnt_ff <= cnt_ff + 1;
end

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_col_we
        assign col_we[j][0] = wr & (cnt_ff == CNT_WIDTH'(SIZE - 1 - j));

        for (genvar d = 0; d < j; d++) begin: gen_dly
            always_ff @(posedge clk or negedge rst_n) begin
                if (~rst_n)
                    col_we[j][d+1] <= 1'b0;
                else
                    col_we[j][d+1] <= col_we[j][d];
            end
        end

        assign o_we[j] = col_we[j][j];
    end
endgenerate

endmodule
