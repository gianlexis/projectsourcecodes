% compare_auctions_social_welfare_with_specialized_bids_FIXED.m
% Complete script comparing social welfare across four auction mechanisms
% MATLAB R2024a

clear; close all; clc;
rng(42);

%% 1) PARAMETERS
Ns = [10, 20, 30];
T = 24;
MC_runs = 20;
C = 120; SOC0 = 60; SOC_min = 12; SOC_max = C;
P_dc_max = 40;
c_deg = 0.01;
b_default = 0.02;
a_mu = 0.40; a_sigma = 0.08;
flex_mu = 0.30; flex_width = 0.05;
seller_reserve = 0.05;
p_max = 0.60;
val = @(a,b,q) max(0, a.*q - b.*(q.^2));

% Load data (common across all auctions)
load_data = [
    1, 2.32, 3.72; 2, 4.26, 4.57; 3, 4.3, 5.805; 4, 3.13, 4.61;
    5, 4.76, 6.25; 6, 3.9, 5.73; 7, 4.06, 5.35; 8, 4.17, 5.2;
    9, 3.8, 5.29; 10, 3.79, 4.94; 11, 4.03, 5.182; 12, 4.45, 5.76;
    13, 5.71, 6.82; 14, 5.54, 6.21; 15, 4.49, 5.42; 16, 2.83, 3.96;
    17, 3.775, 4.51; 18, 4.9, 5.67; 19, 4.8, 5.72; 20, 3.9, 4.94;
    21, 3.836, 4.81; 22, 5.6, 6.3; 23, 4.03, 4.97; 24, 5.441, 6.31;
    25, 4.23, 5.09; 26, 4.38, 5.21; 27, 3.771, 4.67; 28, 3.806, 4.89;
    29, 4.738, 5.64; 30, 5.44, 6.23
];

%% 2) EXPERIMENT LOOP
results = struct([]);
for Ni = 1:numel(Ns)
    N = Ns(Ni);
    fprintf('\n================== N = %d HOUSEHOLDS ==================\n', N);
    
    SW_game = zeros(MC_runs,1);
    SW_seq = zeros(MC_runs,1);
    SW_vcg = zeros(MC_runs,1);
    SW_day = zeros(MC_runs,1);
    
    for run = 1:MC_runs
        % Generate household parameters
        E = round(min(max(normrnd(12, 3, [N,1]), 5), 25), 2);
        a = round(min(max(normrnd(a_mu, a_sigma, [N,1]), 0.20), 0.80), 3);
        b = b_default * ones(N, 1);
        f = round(unifrnd(flex_mu - flex_width, flex_mu + flex_width, [N,1]), 3);
        
        % Generate bids using specialized bid generators
        combBids = generate_combinatorial_bids(N, load_data(1:N,:));
        seqBids = generate_sequential_bids(N, load_data(1:N,:));
        vcgBids = generate_vickrey_bids(N, load_data(1:N,:));
        damBids = generate_dayahead_bids(N, load_data(1:N,:));
        
        % Run auctions with specialized bids
        [q_g, pay_g, seller_g, bat_g] = run_dynamic_stackelberg_game(N, combBids, seller_reserve, p_max, c_deg);
        [q_s, pay_s, seller_s, bat_s] = run_sequential_with_seq_bids(N, T, seqBids, P_dc_max, SOC0, SOC_min, seller_reserve);
        [q_v, pay_v, seller_v, bat_v] = run_vickrey_with_vcg_bids(N, T, vcgBids, P_dc_max, SOC0, SOC_min, seller_reserve, a, b, val);
        [q_d, pay_d, seller_d, bat_d] = run_dayahead_with_dam_bids(N, T, damBids, P_dc_max, SOC0, SOC_min, seller_reserve);
        
        % Calculate social welfare
        SW_game(run) = sum(val(a, b, q_g) - pay_g) + seller_g - c_deg * bat_g;
        SW_seq(run) = sum(val(a, b, q_s) - pay_s) + seller_s - c_deg * bat_s;
        SW_vcg(run) = sum(val(a, b, q_v) - pay_v) + seller_v - c_deg * bat_v;
        SW_day(run) = sum(val(a, b, q_d) - pay_d) + seller_d - c_deg * bat_d;
    end
    
    results(Ni).N = N;
    results(Ni).SW_game_mean = mean(SW_game);
    results(Ni).SW_game_std = std(SW_game);
    results(Ni).SW_seq_mean = mean(SW_seq);
    results(Ni).SW_seq_std = std(SW_seq);
    results(Ni).SW_vcg_mean = mean(SW_vcg);
    results(Ni).SW_vcg_std = std(SW_vcg);
    results(Ni).SW_day_mean = mean(SW_day);
    results(Ni).SW_day_std = std(SW_day);
    
    fprintf('N=%d | SW mean [Game, Seq, VCG, Day] = [%.3f, %.3f, %.3f, %.3f]\n', ...
        N, results(Ni).SW_game_mean, results(Ni).SW_seq_mean, results(Ni).SW_vcg_mean, results(Ni).SW_day_mean);
end

%% 3) PLOT RESULTS
figure('Color','w','Units','normalized','Position',[0.1 0.1 0.7 0.6]);
Ns_plot = [results.N];
game_m = [results.SW_game_mean]; game_s = [results.SW_game_std];
seq_m = [results.SW_seq_mean]; seq_s = [results.SW_seq_std];
vcg_m = [results.SW_vcg_mean]; vcg_s = [results.SW_vcg_std];
day_m = [results.SW_day_mean]; day_s = [results.SW_day_std];
x = 1:length(Ns_plot); hold on; grid on;
errorbar(x-0.3, game_m, game_s, 's-','LineWidth',1.6,'MarkerSize',8);
errorbar(x-0.1, seq_m, seq_s, 'o-','LineWidth',1.6,'MarkerSize',8);
errorbar(x+0.1, vcg_m, vcg_s, 'd-','LineWidth',1.6,'MarkerSize',8);
errorbar(x+0.3, day_m, day_s, '^-','LineWidth',1.6,'MarkerSize',8);
set(gca, 'XTick', x, 'XTickLabel', arrayfun(@num2str, Ns_plot, 'UniformOutput', false));
xlabel('Number of households (N)');
ylabel('Social welfare (USD) — mean ± std');
title('Social welfare: Dynamic Stackelberg vs Sequential vs Vickrey vs Day-ahead');
legend({'Dynamic Stackelberg','Sequential','Vickrey (VCG)','Day-ahead'}, 'Location', 'best');

%% LOCAL FUNCTIONS - BID GENERATORS

function combBids = generate_combinatorial_bids(N, load_data)
    combBids = cell(N,1);
    for hh = 1:N
        avg_load = load_data(hh, 2);
        max_load = load_data(hh, 3);
        budget = max(20, 45 + 15*randn());
        load_profile = generate_load_profile(avg_load, max_load);
        
        num_bundles = randi([3, 6]);
        bundles = cell(num_bundles,1);
        actual_bundles = 0;
        
        for b = 1:num_bundles
            bundle_size = randi([2, 8]);
            start_slot = randi([1, 96-bundle_size+1]);
            bundle_slots = start_slot:(start_slot+bundle_size-1);
            bundle_energy = mean(load_profile(bundle_slots)) * length(bundle_slots) * 0.25;
            bid_price = bundle_energy * (0.15 + 0.10*rand());
            
            if bid_price > 0.05
                actual_bundles = actual_bundles + 1;
                bundles{actual_bundles} = struct('time_slots', bundle_slots, 'energy_required', bundle_energy, 'bid_price', bid_price);
            end
        end
        
        bundles = bundles(1:actual_bundles);
        combBids{hh} = struct('household_id', hh, 'bundles', {bundles}, 'num_bundles', actual_bundles);
    end
end

function seqBids = generate_sequential_bids(N, load_data)
    seqBids = struct('household_id', {}, 'slot_bids', {}, 'num_bids', {});
    for hh = 1:N
        avg_load = load_data(hh, 2);
        max_load = load_data(hh, 3);
        load_profile = generate_load_profile(avg_load, max_load);
        [~, slot_priority] = sort(load_profile, 'descend');
        
        slot_bids = struct('time_slot', {}, 'energy_required', {}, 'bid_price', {});
        for idx = 1:min(24, length(slot_priority))
            slot = slot_priority(idx);
            energy_needed = load_profile(slot) * 0.25;
            bid_price = energy_needed * (0.15 + 0.12*rand());
            slot_bids(idx).time_slot = slot;
            slot_bids(idx).energy_required = energy_needed;
            slot_bids(idx).bid_price = bid_price;
        end
        seqBids(hh).household_id = hh;
        seqBids(hh).slot_bids = slot_bids;
        seqBids(hh).num_bids = length(slot_bids);
    end
end

function vcgBids = generate_vickrey_bids(N, load_data)
    vcgBids = struct('household_id', {}, 'desired_allocation', {}, 'true_valuation', {});
    for hh = 1:N
        avg_load = load_data(hh, 2);
        max_load = load_data(hh, 3);
        load_profile = generate_load_profile(avg_load, max_load);
        desired_allocation = min(sum(load_profile)*0.25, 25);
        true_valuation = desired_allocation * (0.20 + 0.08*rand());
        vcgBids(hh).household_id = hh;
        vcgBids(hh).desired_allocation = desired_allocation;
        vcgBids(hh).true_valuation = true_valuation;
    end
end

function damBids = generate_dayahead_bids(N, load_data)
    damBids = struct('household_id', {}, 'hourly_bids', {}, 'num_hourly_bids', {});
    for hh = 1:N
        avg_load = load_data(hh, 2);
        max_load = load_data(hh, 3);
        load_profile = generate_load_profile(avg_load, max_load);
        
        hourly_bids = struct('hour', {}, 'energy_bid', {}, 'price_bid', {});
        for hour = 1:24
            slots_in_hour = (hour-1)*4 + (1:4);
            hourly_energy = sum(load_profile(slots_in_hour)) * 0.25;
            bid_price = hourly_energy * (0.18 + 0.08*rand());
            hourly_bids(hour).hour = hour;
            hourly_bids(hour).energy_bid = hourly_energy;
            hourly_bids(hour).price_bid = bid_price;
        end
        damBids(hh).household_id = hh;
        damBids(hh).hourly_bids = hourly_bids;
        damBids(hh).num_hourly_bids = 24;
    end
end

function load_profile = generate_load_profile(avg_load, max_load)
    time_slots = 96;
    base_profile = ones(time_slots, 1) * avg_load * 0.4;
    base_profile(29:36) = avg_load * 1.2;
    base_profile(73:88) = max_load * 0.9;
    variation = 1 + 0.15 * (2*rand(time_slots,1) - 1);
    load_profile = base_profile .* variation;
    load_profile = max(avg_load * 0.2, min(max_load, load_profile));
end

%% DYNAMIC STACKELBERG GAME MECHANISM

function [q_alloc, payments, seller_surplus, battery_cycle] = run_dynamic_stackelberg_game(N, combBids, seller_reserve, p_max, c_deg)
    % Extract total desired quantities
    total_desired = zeros(N,1);
    for i = 1:N
        bundles = combBids{i}.bundles;
        for b = 1:length(bundles)
            total_desired(i) = total_desired(i) + bundles{b}.energy_required;
        end
    end
    
    % Limited capacity constraint
    total_capacity = sum(total_desired) * 0.65;
    
    % Determine leader-follower structure
    [~, size_rank] = sort(total_desired, 'descend');
    n_leaders = max(2, floor(N/3));
    leaders = size_rank(1:n_leaders);
    followers = size_rank(n_leaders+1:end);
    
    % Player utility parameters
    beta = 0.015;
    a = 0.35 + 0.15*rand(N,1);
    b = 0.008 + 0.004*rand(N,1);
    
    % Solve using backward induction
    q_leaders = solve_leader_equilibrium(leaders, followers, a, b, beta, p_max, seller_reserve, total_desired, total_capacity);
    
    % Compute follower response
    Q_L_final = sum(q_leaders);
    q_followers_final = solve_follower_equilibrium(Q_L_final, followers, a, b, beta, p_max, total_desired, total_capacity);
    
    % Assemble results
    q_alloc = zeros(N,1);
    q_alloc(leaders) = q_leaders;
    q_alloc(followers) = q_followers_final;
    
    Q_total = sum(q_alloc);
    final_price = max(seller_reserve, p_max - beta*Q_total);
    
    payments = final_price * q_alloc;
    seller_surplus = sum((final_price - seller_reserve) * q_alloc);
    battery_cycle = sum(q_alloc);
    
    % Display results
    fprintf('  Dynamic Stackelberg: Leaders=%d, Followers=%d, Price=$%.3f/kWh, Capacity=%.1f%%\n', ...
            n_leaders, length(followers), final_price, 100*Q_total/total_capacity);
end

function q_leaders = solve_leader_equilibrium(leaders, followers, a, b, beta, p_max, seller_reserve, total_desired, total_capacity)
    n_leaders = length(leaders);
    q_leaders = zeros(n_leaders, 1);
    
    for iter = 1:50
        q_prev = q_leaders;
        
        for li = 1:n_leaders
            leader_idx = leaders(li);
            Q_other_L = sum(q_leaders) - q_leaders(li);
            
            % Grid search for best response
            q_test = linspace(0, min(total_desired(leader_idx), total_capacity*0.5), 20);
            utility = zeros(size(q_test));
            
            for qi = 1:length(q_test)
                Q_L_test = Q_other_L + q_test(qi);
                q_F_response = solve_follower_equilibrium(Q_L_test, followers, a, b, beta, p_max, total_desired, total_capacity);
                
                Q_total = Q_L_test + sum(q_F_response);
                price = max(seller_reserve, p_max - beta*Q_total);
                
                if q_test(qi) > 0
                    utility(qi) = a(leader_idx)*q_test(qi) - b(leader_idx)*q_test(qi)^2 - price*q_test(qi);
                end
            end
            
            [max_util, best_idx] = max(utility);
            if max_util > 0
                q_leaders(li) = q_test(best_idx);
            else
                q_leaders(li) = 0;
            end
        end
        
        % Check convergence
        if max(abs(q_leaders - q_prev)) < 1e-3
            break;
        end
    end
end

function q_F = solve_follower_equilibrium(Q_L, followers, a, b, beta, p_max, total_desired, total_capacity)
    n_f = length(followers);
    q_F = zeros(n_f, 1);
    
    for iter = 1:50
        q_prev = q_F;
        
        for fi = 1:n_f
            f = followers(fi);
            Q_other_F = sum(q_F) - q_F(fi);
            
            numerator = a(f) - p_max + beta*(Q_L + Q_other_F);
            denominator = 2*b(f) + beta;
            q_br = max(0, numerator / denominator);
            q_F(fi) = min(q_br, total_desired(f));
        end
        
        if max(abs(q_F - q_prev)) < 1e-4
            break;
        end
    end
    
    % Enforce capacity constraint
    Q_total = Q_L + sum(q_F);
    if Q_total > total_capacity
        scale = max(0, (total_capacity - Q_L) / sum(q_F));
        q_F = q_F * scale;
    end
end

%% OTHER AUCTION MECHANISMS

function [q_alloc, payments, seller_surplus, battery_cycle] = run_sequential_with_seq_bids(N, T, seqBids, P_dc_max, SOC0, SOC_min, seller_reserve)
    q_alloc = zeros(N,1); payments = zeros(N,1);
    seller_surplus = 0; battery_cycle = 0;
    SOC = SOC0;
    
    for t = 1:T
        capacity = min(P_dc_max, max(0, SOC - SOC_min));
        if capacity <= 1e-12, continue; end
        
        bids_this_hour = [];
        for i = 1:N
            for b = 1:seqBids(i).num_bids
                if seqBids(i).slot_bids(b).time_slot >= (t-1)*4+1 && seqBids(i).slot_bids(b).time_slot <= t*4
                    energy = seqBids(i).slot_bids(b).energy_required;
                    price_per_kwh = seqBids(i).slot_bids(b).bid_price/energy;
                    bids_this_hour = [bids_this_hour; i, energy, price_per_kwh]; %#ok<AGROW>
                end
            end
        end
        
        if isempty(bids_this_hour), continue; end
        [~, idx] = sort(bids_this_hour(:,3), 'descend');
        allocated = 0;
        for k = 1:size(bids_this_hour,1)
            i = bids_this_hour(idx(k),1);
            take = min(bids_this_hour(idx(k),2), capacity - allocated);
            if take > 1e-12
                q_alloc(i) = q_alloc(i) + take;
                payments(i) = payments(i) + take * bids_this_hour(idx(k),3);
                seller_surplus = seller_surplus + (bids_this_hour(idx(k),3) - seller_reserve) * take;
                allocated = allocated + take;
            end
            if allocated >= capacity - 1e-12, break; end
        end
        SOC = SOC - allocated;
        battery_cycle = battery_cycle + allocated;
    end
end

function [q_alloc, payments, seller_surplus, battery_cycle] = run_vickrey_with_vcg_bids(N, T, vcgBids, P_dc_max, SOC0, SOC_min, seller_reserve, a, b, val)
    q_alloc = zeros(N,1); 
    payments = zeros(N,1);
    seller_surplus = 0; 
    battery_cycle = 0;
    SOC = SOC0;
    
    valuations = zeros(N,1);
    desired = zeros(N,1);
    for i = 1:N
        valuations(i) = vcgBids(i).true_valuation;
        desired(i) = vcgBids(i).desired_allocation;
    end
    
    for t = 1:T
        capacity = min(P_dc_max, max(0, SOC - SOC_min));
        if capacity <= 1e-12, continue; end
        
        hourly_desired = desired / T;
        hourly_val = valuations / T;
        
        val_per_unit = hourly_val ./ hourly_desired;
        val_per_unit(hourly_desired <= 0) = 0;
        [~, idx] = sort(val_per_unit, 'descend');
        
        allocated = 0;
        winners = [];
        winner_q = [];
        
        for k = 1:N
            i = idx(k);
            if hourly_desired(i) <= 1e-12, continue; end
            take = min(hourly_desired(i), capacity - allocated);
            if take > 1e-12
                winners(end+1) = i; %#ok<AGROW>
                winner_q(end+1) = take; %#ok<AGROW>
                allocated = allocated + take;
            end
            if allocated >= capacity - 1e-12, break; end
        end
        
        for w = 1:numel(winners)
            j = winners(w);
            qj = winner_q(w);
            
            sw_with = 0;
            for u = 1:numel(winners)
                iu = winners(u);
                sw_with = sw_with + (hourly_val(iu) / hourly_desired(iu)) * winner_q(u);
            end
            
            cap_without = capacity;
            other_val_per_unit = val_per_unit;
            other_val_per_unit(j) = -inf;
            other_desired = hourly_desired;
            other_desired(j) = 0;
            
            [~, idx2] = sort(other_val_per_unit, 'descend');
            alloc2 = 0;
            sw_without = 0;
            
            for k2 = 1:N
                i2 = idx2(k2);
                if other_desired(i2) <= 1e-12, continue; end
                take2 = min(other_desired(i2), cap_without - alloc2);
                if take2 > 1e-12
                    sw_without = sw_without + (hourly_val(i2) / hourly_desired(i2)) * take2;
                    alloc2 = alloc2 + take2;
                end
                if alloc2 >= cap_without - 1e-12, break; end
            end
            
            payment_j = max(0, sw_without - (sw_with - (hourly_val(j)/hourly_desired(j)) * qj));
            
            q_alloc(j) = q_alloc(j) + qj;
            payments(j) = payments(j) + payment_j;
            seller_surplus = seller_surplus + max(0, payment_j - seller_reserve * qj);
            battery_cycle = battery_cycle + qj;
        end
        
        SOC = SOC - allocated;
    end
end

function [q_alloc, payments, seller_surplus, battery_cycle] = run_dayahead_with_dam_bids(N, T, damBids, P_dc_max, SOC0, SOC_min, seller_reserve)
    q_alloc = zeros(N,1); payments = zeros(N,1);
    seller_surplus = 0; battery_cycle = 0;
    SOC = SOC0;
    
    for hour = 1:24
        capacity = min(P_dc_max, max(0, SOC - SOC_min));
        if capacity <= 1e-12, continue; end
        
        bids_this_hour = [];
        for i = 1:N
            if hour <= damBids(i).num_hourly_bids
                energy = damBids(i).hourly_bids(hour).energy_bid;
                price_per_kwh = damBids(i).hourly_bids(hour).price_bid / energy;
                bids_this_hour = [bids_this_hour; i, energy, price_per_kwh]; %#ok<AGROW>
            end
        end
        
        if isempty(bids_this_hour), continue; end
        [~, idx] = sort(bids_this_hour(:,3), 'descend');
        allocated = 0;
        for k = 1:size(bids_this_hour,1)
            i = bids_this_hour(idx(k),1);
            take = min(bids_this_hour(idx(k),2), capacity - allocated);
            if take > 1e-12
                q_alloc(i) = q_alloc(i) + take;
                payments(i) = payments(i) + take * bids_this_hour(idx(k),3);
                seller_surplus = seller_surplus + (bids_this_hour(idx(k),3) - seller_reserve) * take;
                allocated = allocated + take;
            end
            if allocated >= capacity - 1e-12, break; end
        end
        SOC = SOC - allocated;
        battery_cycle = battery_cycle + allocated;
    end
end