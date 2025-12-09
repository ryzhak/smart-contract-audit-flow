// Number can not be 1
rule high_numberNot1() {
    method f;
    env e;
    calldataarg args;

    require number(e) != 1, "Invariant holds initially";

    f(e, args);

    assert number(e) != 1;
}
