pragma circom 2.0.0;

include "circomlib/circuits/comparators.circom";
include "circomlib/circuits/poseidon.circom";

template BuyerCircuit() {
    signal input sid;
    signal input com_AB;
    signal input h_D;
    signal input s_nu;
    signal input t_b;
    signal input S0_x_re;
    signal input S0_x_im;
    signal input S0_y_re;
    signal input S0_y_im;
    signal input mpk_x;
    signal input mpk_y;
    signal input pk_S_x;
    signal input pk_S_y;
    signal input uid_S;

    signal input AB[20];
    signal input omega_B;
    signal input uid_B;
    signal input tau_prime;
    signal input tau_calc;
    signal input U0_a[5];
    signal input U0_u[5];
    signal input z_a[5];
    signal input nu_a[5];
    signal input D[100];
    signal input cred_x_re;
    signal input cred_x_im;
    signal input cred_y_re;
    signal input cred_y_im;

    signal isEqSums[5];
    component eq_comps[5][20];
    signal eq_outs[5][20];
    for (var i = 0; i < 5; i++) {
        for (var j = 0; j < 20; j++) {
            eq_comps[i][j] = IsEqual();
            eq_comps[i][j].in[0] <== U0_a[i];
            eq_comps[i][j].in[1] <== AB[j];
            eq_outs[i][j] <== eq_comps[i][j].out;
        }
        isEqSums[i] <== eq_outs[i][0] + eq_outs[i][1] + eq_outs[i][2] + eq_outs[i][3] + eq_outs[i][4] + eq_outs[i][5] + eq_outs[i][6] + eq_outs[i][7] + eq_outs[i][8] + eq_outs[i][9] + eq_outs[i][10] + eq_outs[i][11] + eq_outs[i][12] + eq_outs[i][13] + eq_outs[i][14] + eq_outs[i][15] + eq_outs[i][16] + eq_outs[i][17] + eq_outs[i][18] + eq_outs[i][19];
        isEqSums[i] === 1;
        U0_u[i] === z_a[i] - nu_a[i];
    }

    tau_prime === tau_calc;

    signal output agg;
    component poseidon_agg = Poseidon(14);
    poseidon_agg.inputs[0] <== sid;
    poseidon_agg.inputs[1] <== com_AB;
    poseidon_agg.inputs[2] <== h_D;
    poseidon_agg.inputs[3] <== s_nu;
    poseidon_agg.inputs[4] <== t_b;
    poseidon_agg.inputs[5] <== S0_x_re;
    poseidon_agg.inputs[6] <== S0_x_im;
    poseidon_agg.inputs[7] <== S0_y_re;
    poseidon_agg.inputs[8] <== S0_y_im;
    poseidon_agg.inputs[9] <== mpk_x;
    poseidon_agg.inputs[10] <== mpk_y;
    poseidon_agg.inputs[11] <== pk_S_x;
    poseidon_agg.inputs[12] <== pk_S_y;
    poseidon_agg.inputs[13] <== uid_S;
    agg <== poseidon_agg.out;
}

component main = BuyerCircuit();
