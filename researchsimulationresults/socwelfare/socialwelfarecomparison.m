% compare_auctions_social_welfare_ga.m
% MATLAB R2024a
% Social welfare comparison for households sharing a common ESS using:
% - Combinatorial auction (GA)
% - Sequential auction (hourly)
% - Vickrey (VCG) auction
% - Day-ahead auction
%
% This code:
% 1) Initializes parameters
% 2) Builds synthetic hourly demand from household totals
% 3) Generates bids for each mechanism (bid generators)
% 4) Implements each mechanism separately with clear steps
% 5) Runs Monte Carlo experiments for N in {10,20,30}
% 6) Visualizes mean ± std social welfare across mechanisms

clear; close all; clc;
rng(42);  % reproducible

%% ====== 0) REQUIREMENTS CHECK ============================================
if exist('ga','file') ~= 2
    error(['Global Optimization Toolbox function "ga" not found.\n' ...
           'Please install/enable the Global Optimization Toolbox.']);
end

%% ====== 1) PARAMETERS ====================================================
% Cohorts
Ns = [10, 20, 30];

% Time & simulation
T = 24;                     % hours
MC_runs = 20;               % Monte Carlo trials per N
demand_noise_pct = 0.05;    % 5% hour-level demand noise

% ESS (shared battery)
C = 120;        % kWh capacity
SOC0 = 60;      % kWh initial SOC
SOC_min = 12;   % kWh min SOC
SOC_max = C;    % kWh max SOC
P_ch_max = 40;  % kW max charge
P_dc_max = 40;  % kW max discharge
eta_rt = 0.90;  % round-trip
eta_ch = sqrt(eta_rt);
eta_dc = sqrt(eta_rt);
c_deg  = 0.01;  % USD/kWh cycled (wear cost)

% Valuation (households)
b_default = 0.02;           % USD/kWh^2
a_mu = 0.40; a_sigma = 0.08; % USD/kWh
flex_mu = 0.30; flex_width = 0.05; % flexible share

% Market/pricing
p_grid = 0.20;          % USD/kWh (reference)
seller_reserve = 0.05;  % USD/kWh
p_max = 0.60;           % USD/kWh cap
min_bid_increment = 0.01;
budget_cap = 10;        % USD/day/HH

% Day-ahead
day_ahead_base = 0.18;  % USD/kWh
day_ahead_variation = 0.05;

% Combinatorial bidding knobs
max_bundle_len = 4;         % hours
max_bundles_per_bidder = 5; % per HH

% GA (Optimization Toolbox) options for combinatorial auction
ga_opts = optimoptions(@ga, ...
    'PopulationType','bitstring', ...
    'PopulationSize',200, ...
    'MaxGenerations',200, ...
    'UseParallel',false, ...
    'Display','final');   % show GA progress in command window

% Valuation and marginal utility
val = @(a,b,q) max(0, a.*q - b.*(q.^2));  % vectorized
marginal = @(a,b,q) a - 2*b.*q;

% Normalized daily shape (peaky evening)
base_shape = [0.4, 0.35, 0.3, 0.28, 0.3, 0.6, 0.9, 1.0, 1.1, 1.0, ...
              0.9, 0.85, 0.8, 0.85, 0.9, 1.0, 1.2, 1.4, 1.6, 1.8, ...
              1.6, 1.2, 0.8, 0.5];
base_shape = base_shape / sum(base_shape);

%% ====== 2) EXPERIMENT LOOP ==============================================
results = struct([]);
for Ni = 1:numel(Ns)
    N = Ns(Ni);
    fprintf('\n================== N = %d HOUSEHOLDS ==================\n', N);

    % Preallocate welfare arrays across Monte-Carlo runs
    SW_comb = zeros(MC_runs,1);
    SW_seq  = zeros(MC_runs,1);
    SW_vcg  = zeros(MC_runs,1);
    SW_day  = zeros(MC_runs,1);

    for run = 1:MC_runs
        %% ---- 2.1) Create household parameters & hourly demand -----------
        % Daily energy per HH (kWh) — heterogeneous but realistic
        E = round(min(max(normrnd(12, 3, [N,1]), 5), 25), 2);

        % Valuation coefficients per HH
        a = round(min(max(normrnd(a_mu, a_sigma, [N,1]), 0.20), 0.80), 3);
        b = b_default * ones(N,1);

        % Flexible share per HH (fraction of daily energy)
        f = round(unifrnd(flex_mu - flex_width, flex_mu + flex_width, [N,1]), 3);

        % Hourly baseline demand L(i,t)
        L = zeros(N,T);
        for i = 1:N
            L(i,:) = E(i) * base_shape;                            % scale by daily energy
            L(i,:) = L(i,:) .* (1 + demand_noise_pct * randn(1,T)); % add 5% noise
            L(i,:) = max(L(i,:), 0);
        end

        %% ---- 2.2) BID GENERATORS (SEPARATE FOR EACH MECHANISM) ---------
        % Combinatorial (bundles of hours), generated per HH
        bidsComb = generate_bids_combinatorial(N, T, a, b, f, E, base_shape, ...
                                               seller_reserve, max_bundle_len, ...
                                               max_bundles_per_bidder, val);

        % Hourly bids/quantities used by Sequential, VCG, Day-ahead
        [bidsHourly, qtyHourlyDesired] = generate_bids_hourly(N, T, a, b, f, E, ...
                                                              base_shape, p_max, val);

        %% ---- 2.3) IMPLEMENT EACH MECHANISM SEPARATELY -------------------
        % (A) Combinatorial Auction (with GA)
        [q_c, pay_c, seller_c, bat_c] = run_combinatorial_ga(...
            N, T, bidsComb, a, b, P_dc_max, SOC0, SOC_min, c_deg, ...
            seller_reserve, b_default, val, ga_opts);

        % (B) Sequential Auction (hourly highest-bid allocation)
        [q_s, pay_s, seller_s, bat_s] = run_sequential(...
            N, T, bidsHourly, qtyHourlyDesired, P_dc_max, SOC0, SOC_min, seller_reserve);

        % (C) Vickrey (VCG) Auction (hourly pivot payments)
        [q_v, pay_v, seller_v, bat_v] = run_vickrey(...
            N, T, bidsHourly, qtyHourlyDesired, P_dc_max, SOC0, SOC_min, ...
            seller_reserve, a, b, val);

        % (D) Day-ahead Auction (price-ordered planned allocation)
        [q_d, pay_d, seller_d, bat_d] = run_dayahead(...
            N, T, bidsHourly, qtyHourlyDesired, P_dc_max, SOC0, SOC_min, ...
            seller_reserve, p_max, day_ahead_base, day_ahead_variation, ...
            marginal, a, b);

        %% ---- 2.4) SOCIAL WELFARE COMPUTATION ---------------------------
        SW_comb(run) = sum(val(a, b, q_c) - pay_c) + seller_c - c_deg * bat_c;
        SW_seq(run)  = sum(val(a, b, q_s) - pay_s) + seller_s - c_deg * bat_s;
        SW_vcg(run)  = sum(val(a, b, q_v) - pay_v) + seller_v - c_deg * bat_v;
        SW_day(run)  = sum(val(a, b, q_d) - pay_d) + seller_d - c_deg * bat_d;
    end

    % Store stats
    results(Ni).N = N;
    results(Ni).SW_comb_mean = mean(SW_comb); results(Ni).SW_comb_std = std(SW_comb);
    results(Ni).SW_seq_mean  = mean(SW_seq);  results(Ni).SW_seq_std  = std(SW_seq);
    results(Ni).SW_vcg_mean  = mean(SW_vcg);  results(Ni).SW_vcg_std  = std(SW_vcg);
    results(Ni).SW_day_mean  = mean(SW_day);  results(Ni).SW_day_std  = std(SW_day);

    fprintf('N=%d | SW mean [Comb, Seq, VCG, Day] = [%.3f, %.3f, %.3f, %.3f]\n', ...
        N, results(Ni).SW_comb_mean, results(Ni).SW_seq_mean, ...
        results(Ni).SW_vcg_mean, results(Ni).SW_day_mean);
end

%% ====== 3) VISUALIZATION =================================================
figure('Color','w','Units','normalized','Position',[0.1 0.1 0.7 0.6]);
Ns_plot = [results.N];
comb_m = [results.SW_comb_mean]; comb_s = [results.SW_comb_std];
seq_m  = [results.SW_seq_mean];  seq_s  = [results.SW_seq_std];
vcg_m  = [results.SW_vcg_mean];  vcg_s  = [results.SW_vcg_std];
day_m  = [results.SW_day_mean];  day_s  = [results.SW_day_std];

x = 1:length(Ns_plot); hold on; grid on;
errorbar(x-0.3, comb_m, comb_s, 's-','LineWidth',1.6,'MarkerSize',8);
errorbar(x-0.1, seq_m,  seq_s,  'o-','LineWidth',1.6,'MarkerSize',8);
errorbar(x+0.1, vcg_m,  vcg_s,  'd-','LineWidth',1.6,'MarkerSize',8);
errorbar(x+0.3, day_m,  day_s,  '^-','LineWidth',1.6,'MarkerSize',8);
set(gca,'XTick',x,'XTickLabel',arrayfun(@num2str,Ns_plot,'UniformOutput',false));
xlabel('Number of households (N)');
ylabel('Social welfare (USD) — mean ± std');
title('Social welfare comparison: Combinatorial vs Sequential vs VCG vs Day-ahead');
legend({'Combinatorial (GA)','Sequential','Vickrey (VCG)','Day-ahead'}, 'Location','best');

%% ===================== LOCAL FUNCTIONS ==================================
% --------------------- Bid Generators ------------------------------------
function bidsComb = generate_bids_combinatorial(N, T, a, b, f, E, base_shape, ...
                                seller_reserve, max_bundle_len, max_bundles_per_bidder, val)
% Generate per-household combinatorial bundle bids:
% Each bundle = struct('hours', [indices], 'qty', kWh, 'price', USD/kWh)
    bidsComb = cell(N,1);
    for i = 1:N
        total_flex = f(i) * E(i);
        flex_profile = base_shape .* total_flex;

        bundles = struct('hours',{},'qty',{},'price',{});
        cnt = 0; attempted = 0;
        while cnt < max_bundles_per_bidder && attempted < max_bundles_per_bidder*4
            len   = randi([1, max_bundle_len]);
            start = randi([1, T - len + 1]);
            hours = start:(start+len-1);
            qty   = max(0.1, sum(flex_profile(hours)) * (0.8 + 0.4*rand())); % 80–120%
            v_bid = val(a(i), b(i), qty);
            p_bid = max(seller_reserve, (v_bid / qty) * (0.6 + 0.8*rand())); % 0.6–1.4 of avg value
            cnt = cnt + 1; attempted = attempted + 1;
            bundles(cnt).hours = hours;
            bundles(cnt).qty   = qty;
            bundles(cnt).price = round(p_bid,3);
        end
        bidsComb{i} = bundles;
    end
end

function [bidsHourly, qtyHourlyDesired] = generate_bids_hourly(N, T, a, b, f, E, base_shape, p_max, val)
% Generate per-household hourly bids (price and desired qty) used in
% sequential, VCG, and day-ahead auctions.
    bidsHourly = zeros(N,T);
    qtyHourlyDesired = zeros(N,T);
    for i = 1:N
        total_flex = f(i) * E(i);
        flex_profile = base_shape .* total_flex;  % desired hourly flexible kWh
        % Bid price per hour: bounded by p_max and proportional to valuation slope
        % Using a smoothed willingness to pay around a(i)
        bidsHourly(i,:) = min(max(a(i) * (0.9 + 0.2*rand(1,T)), 0.05), p_max);
        qtyHourlyDesired(i,:) = flex_profile;
    end
end

% --------------------- Mechanisms ----------------------------------------
function [q_alloc, payments, seller_surplus, battery_cycle] = run_combinatorial_ga(...
    N, T, bidsComb, a, b, P_dc_max, SOC0, SOC_min, c_deg, seller_reserve, b_default, val, ga_opts)
% Combinatorial allocation via GA over bundle selection
% Chromosome: bitstring over all candidate bundles from all HHs

    % Flatten bids
    owners   = [];         % owner index per bundle
    qty_bid  = [];         % kWh per bundle
    price_bid= [];         % USD/kWh per bundle
    hours_bid= {};         % cell of hour vectors

    for i = 1:N
        B = bidsComb{i};
        for k = 1:numel(B)
            owners(end+1,1)    = i;                 %#ok<AGROW>
            qty_bid(end+1,1)   = B(k).qty;          %#ok<AGROW>
            price_bid(end+1,1) = B(k).price;        %#ok<AGROW>
            hours_bid{end+1,1} = B(k).hours;        %#ok<AGROW>
        end
    end
    nbids = numel(qty_bid);

    if nbids == 0
        q_alloc = zeros(N,1); payments = zeros(N,1);
        seller_surplus = 0; battery_cycle = 0; return;
    end

    % Welfare contribution per bundle at face value:
    % bidder utility + seller surplus - degradation
    % utility approximated using bidder's valuation of total qty in bundle
    bundle_value = zeros(nbids,1);
    for j = 1:nbids
        i = owners(j);
        bundle_value(j) = val(a(i), b_default, qty_bid(j)) ...
                        - price_bid(j) * qty_bid(j); % bidder utility (value - payment)
    end

    % GA Fitness (to MAXIMIZE welfare -> MINIMIZE negative)
    function cost = fitness(x)
        x = round(x(:));
        if ~any(x), cost = 0; return; end

        sel = find(x==1);
        discharge_hour = zeros(1,T);
        total_energy = 0; bidder_utility = 0; seller_surp = 0;

        for s = sel'
            hrs = hours_bid{s};
            q   = qty_bid(s);
            per_hr = q / numel(hrs);
            discharge_hour(hrs) = discharge_hour(hrs) + per_hr;
            total_energy = total_energy + q;

            i = owners(s);
            v  = val(a(i), b_default, q);     % value for bundle q
            p  = price_bid(s) * q;            % payment if accepted (proxy)
            bidder_utility = bidder_utility + (v - p);
            seller_surp    = seller_surp    + (price_bid(s) - seller_reserve) * q;
        end

        % Hard constraints: hourly discharge & SOC energy
        if any(discharge_hour > P_dc_max + 1e-9), cost = 1e6; return; end
        if total_energy > (SOC0 - SOC_min) + 1e-9, cost = 1e6; return; end

        % Degradation
        deg_cost = c_deg * total_energy;

        welfare = bidder_utility + seller_surp - deg_cost;
        cost = -welfare; % GA minimizes
    end

    % Use GA
    IntCon = []; A=[]; b=[]; Aeq=[]; beq=[]; lb=[]; ub=[]; nonlcon=[];
    [xbest, ~] = ga(@fitness, nbids, A, b, Aeq, beq, lb, ub, nonlcon, ga_opts);

    % Build allocation & payments
    sel = find(round(xbest(:))==1);
    q_alloc = zeros(N,1); payments = zeros(N,1);
    seller_surplus = 0; battery_cycle = 0;

    for s = sel'
        i = owners(s);
        q = qty_bid(s);
        p = price_bid(s) * q;
        q_alloc(i)      = q_alloc(i) + q;
        payments(i)     = payments(i) + p;
        seller_surplus  = seller_surplus + (price_bid(s) - seller_reserve) * q;
        battery_cycle   = battery_cycle + q;
    end
end

function [q_alloc, payments, seller_surplus, battery_cycle] = run_sequential(...
    N, T, bidsHourly, qtyHourlyDesired, P_dc_max, SOC0, SOC_min, seller_reserve)
% Sequential hourly auction: each hour sell up to capacity to highest bids
    q_alloc = zeros(N,1); payments = zeros(N,1);
    seller_surplus = 0; battery_cycle = 0;
    SOC = SOC0;

    for t = 1:T
        prices = bidsHourly(:,t);
        qtys   = qtyHourlyDesired(:,t);

        capacity = min(P_dc_max, max(0, SOC - SOC_min));
        if capacity <= 1e-12, continue; end

        [pr_sorted, idx] = sort(prices, 'descend');
        allocated = 0;

        for k = 1:N
            i = idx(k);
            if pr_sorted(k) < seller_reserve, break; end
            take = min(qtys(i), capacity - allocated);
            if take > 1e-12
                q_alloc(i)     = q_alloc(i) + take;
                payments(i)    = payments(i) + take * pr_sorted(k);
                seller_surplus = seller_surplus + (pr_sorted(k) - seller_reserve) * take;
                allocated      = allocated + take;
            end
            if allocated >= capacity - 1e-12, break; end
        end

        SOC = SOC - allocated;             % discharge used
        battery_cycle = battery_cycle + allocated;
    end
end

function [q_alloc, payments, seller_surplus, battery_cycle] = run_vickrey(...
    N, T, bidsHourly, qtyHourlyDesired, P_dc_max, SOC0, SOC_min, seller_reserve, a, b, val)
% VCG (per hour): allocate to maximize value given prices as bids, pay externality

    q_alloc = zeros(N,1); payments = zeros(N,1);
    seller_surplus = 0; battery_cycle = 0;
    SOC = SOC0;

    for t = 1:T
        prices = bidsHourly(:,t);
        qtys   = qtyHourlyDesired(:,t);

        capacity = min(P_dc_max, max(0, SOC - SOC_min));
        if capacity <= 1e-12, continue; end

        % Allocate greedily by price (proxy for value)
        [~, idx] = sort(prices, 'descend');
        allocated = 0; winners = []; winner_q = [];
        for k = 1:N
            i = idx(k);
            take = min(qtys(i), capacity - allocated);
            if take > 1e-12
                winners(end+1) = i;           %#ok<AGROW>
                winner_q(end+1) = take;       %#ok<AGROW>
                allocated = allocated + take;
            end
            if allocated >= capacity - 1e-12, break; end
        end

        % VCG (Clarke pivot) payments per winner
        for w = 1:numel(winners)
            j  = winners(w);
            qj = winner_q(w);

            % Welfare of other winners WITH j
            others_with = 0;
            for u = 1:numel(winners)
                if winners(u) ~= j
                    iu = winners(u);
                    others_with = others_with + ...
                        ( val(a(iu), b(iu), winner_q(u)) - prices(iu) * winner_q(u) );
                end
            end

            % Welfare of others WITHOUT j (re-allocate freed capacity)
            cap_wo = capacity - qj;
            other_prices = prices; other_prices(j) = -inf;
            [op, oidx] = sort(other_prices, 'descend');
            alloc2 = 0; others_without = 0;
            for m = 1:N
                ii = oidx(m);
                if ii == j || op(m) < 0, continue; end
                take2 = min(qtys(ii), cap_wo - alloc2);
                if take2 > 1e-12
                    others_without = others_without + ...
                        ( val(a(ii), b(ii), take2) - prices(ii) * take2 );
                    alloc2 = alloc2 + take2;
                end
                if alloc2 >= cap_wo - 1e-12, break; end
            end

            % Pivot payment = externality + own bid for own allocation (consistent scalar)
            payment_j = others_without - others_with + prices(j) * qj;
            payment_j = max(0, payment_j); % non-negative

            q_alloc(j)     = q_alloc(j) + qj;
            payments(j)    = payments(j) + payment_j;
            seller_surplus = seller_surplus + (payment_j - seller_reserve*qj);
            battery_cycle  = battery_cycle + qj;
        end

        SOC = SOC - allocated;
    end
end

function [q_alloc, payments, seller_surplus, battery_cycle] = run_dayahead(...
    N, T, bidsHourly, qtyHourlyDesired, P_dc_max, SOC0, SOC_min, seller_reserve, ...
    p_max, day_ahead_base, day_ahead_variation, marginal, a, b)
% Day-ahead: plan allocations using a merit order across (i,t) by "marginal value"
% and pay a smoothed price between bid and DA base.

    q_alloc = zeros(N,1); payments = zeros(N,1);
    seller_surplus = 0; battery_cycle = 0;
    SOC = SOC0;

    % Build items (i,t)
    items = struct('i',{},'t',{},'qty',{},'price',{},'score',{});
    for i = 1:N
        for t = 1:T
            items(end+1).i = i; %#ok<AGROW>
            items(end).t   = t;
            items(end).qty = qtyHourlyDesired(i,t);
            items(end).price = bidsHourly(i,t);
            % score = marginal value proxy at q=0 (higher first)
            items(end).score = max(0, marginal(a(i), b(i), 0));
        end
    end

    % Sort by score (then by price), descending
    [~, ord] = sortrows([[items.score].', [items.price].'], [-1, -1]);

    for k = 1:numel(ord)
        it = items(ord(k));
        if it.qty <= 1e-12, continue; end

        capacity = min(P_dc_max, max(0, SOC - SOC_min));
        if capacity <= 1e-12, break; end

        take = min(it.qty, capacity);
        if take > 1e-12
            % Price: mid of (bid, DA base ± spread cap) but not exceeding p_max
            da_ref = max(0, day_ahead_base + day_ahead_variation*(2*rand-1));
            price_paid = min(p_max, max(seller_reserve, 0.5*(it.price + da_ref)));

            q_alloc(it.i)    = q_alloc(it.i) + take;
            payments(it.i)   = payments(it.i) + price_paid * take;
            seller_surplus   = seller_surplus + (price_paid - seller_reserve) * take;
            battery_cycle    = battery_cycle + take;
            SOC              = SOC - take;
        end
    end
end