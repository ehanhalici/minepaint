/* T006 fikstur: islev isaretcisi uzerinden cagri kenar degildir; ozet satirindaki "dolayli" sayaci bunu sayar.
   Beklenen: ind_call icinde tam 1 dolayli cagri, ind_direct icinde 0 (oz-sinama: scripts/check_tailcall.py). */
static int ind_leaf(int x) { return x + 1; }
int ind_call(int (*f)(int)) { return f(1); }
int ind_direct(void) { return ind_leaf(1); }
