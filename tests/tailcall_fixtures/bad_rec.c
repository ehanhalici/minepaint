/* T001 fikstur (elle yazilmis C): ozyineleme (oz ve karsilikli). Beklenen: c_fact, c_even, c_odd. */
int c_odd(int n);
int c_fact(int n) { return n <= 1 ? 1 : n * c_fact(n - 1); }
int c_even(int n) { return n == 0 ? 1 : c_odd(n - 1); }
int c_odd(int n) { return n == 0 ? 0 : c_even(n - 1); }
