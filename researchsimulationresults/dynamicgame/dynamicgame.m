% Complete script comparing social welfare across four auction mechanisms
% MATLAB R2024a - Dynamic Games Implementation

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
results_metrics = cell(numel(Ns), 1);

for Ni = 1:numel(Ns)
    N = Ns(Ni);
    fprintf('\n================== N = %d HOUSEHOLDS ==================\n', N);
    
    % Initialize storage for Monte Carlo runs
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
        [q_g, pay_g, seller_g, bat_g, game_metrics] = run_dynamic_game_auction(N, T, combBids, P_dc_max, SOC0, SOC_min, seller_reserve, p_max, a, b);
        [q_s, pay_s, seller_s, bat_s] = run_sequential_with_seq_bids(N, T, seqBids, P_dc_max, SOC0, SOC_min, seller_reserve);
        [q_v, pay_v, seller_v, bat_v] = run_vickrey_with_vcg_bids(N, T, vcgBids, P_dc_max, SOC0, SOC_min, seller_reserve, a, b, val);
        [q_d, pay_d, seller_d, bat_d] = run_dayahead_with_dam_bids(N, T, damBids, P_dc_max, SOC0, SOC_min, seller_reserve);
        
        % Calculate social welfare
        SW_game(run) = sum(val(a, b, q_g) - pay_g) + seller_g - c_deg * bat_g;
        SW_seq(run) = sum(val(a, b, q_s) - pay_s) + seller_s - c_deg * bat_s;
        SW_vcg(run) = sum(val(a, b, q_v) - pay_v) + seller_v - c_deg * bat_v;
        SW_day(run) = sum(val(a, b, q_d) - pay_d) + seller_d - c_deg * bat_d;
        
        % Store dynamic game metrics for first run to visualize
        if run == 1
            results_metrics{Ni} = game_metrics;
        end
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
    
    % Verify metrics were stored
    if ~isempty(results_metrics{Ni})
        fprintf('  -> Metrics stored successfully for N=%d\n', N);
    else
        fprintf('  -> WARNING: No metrics stored for N=%d\n', N);
    end
end

%% 3) PLOT RESULTS
% Figure 1: Social Welfare Comparison
figure('Color','w','Units','normalized','Position',[0.05 0.5 0.4 0.4]);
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
xlabel('Number of households (N)','FontSize',12);
ylabel('Social welfare (USD) - mean ± std','FontSize',12);
title('Social Welfare Comparison Across Auction Mechanisms','FontSize',13,'FontWeight','bold');
legend({'Dynamic Game','Sequential','Vickrey (VCG)','Day-ahead'}, 'Location', 'best','FontSize',11);

% Figure 2: Price Evolution Over Time - All N values
figure('Color','w','Units','normalized','Position',[0.05 0.05 0.9 0.35]);
for plot_idx = 1:3
    subplot(1,3,plot_idx);
    N_current = Ns(plot_idx);
    
    if plot_idx > length(results_metrics) || isempty(results_metrics{plot_idx})
        fprintf('WARNING: No metrics available for N=%d, skipping price plot\n', N_current);
        continue;
    end
    
    metrics = results_metrics{plot_idx};
    
    % Plot with phase shading
    y_lim = [0, max(max(metrics.price_history)*1.15, seller_reserve*2)];
    hold on;
    
    % Add shaded regions for game phases
    patch([1 8 8 1], [y_lim(1) y_lim(1) y_lim(2) y_lim(2)], [0.9 0.95 0.9], ...
        'FaceAlpha', 0.3, 'EdgeColor', 'none');
    patch([9 16 16 9], [y_lim(1) y_lim(1) y_lim(2) y_lim(2)], [0.95 0.95 0.7], ...
        'FaceAlpha', 0.3, 'EdgeColor', 'none');
    patch([17 24 24 17], [y_lim(1) y_lim(1) y_lim(2) y_lim(2)], [1 0.8 0.8], ...
        'FaceAlpha', 0.3, 'EdgeColor', 'none');
    
    % Plot price evolution
    plot(1:T, metrics.price_history, 'LineWidth', 2.5, 'Color', [0.2 0.4 0.8]);
    
    % Add reference line for seller reserve
    plot([1 T], [seller_reserve seller_reserve], 'k--', 'LineWidth', 1, 'HandleVisibility', 'off');
    
    grid on;
    xlabel('Time Period (hour)','FontSize',11);
    ylabel('Market Price ($/kWh)','FontSize',11);
    title(sprintf('Price Evolution (N=%d)', N_current),'FontSize',12,'FontWeight','bold');
    
    % Phase labels
    text(4.5, y_lim(2)*0.93, 'Early', 'FontSize', 9, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    text(12.5, y_lim(2)*0.93, 'Mid', 'FontSize', 9, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    text(20.5, y_lim(2)*0.93, 'Late', 'FontSize', 9, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    ylim(y_lim);
    xlim([1 T]);
end
sgtitle('Dynamic Game: Price Evolution Across Different Market Sizes', 'FontSize', 14, 'FontWeight', 'bold');

% Figure 3: Capacity Dynamics - All N values
figure('Color','w','Units','normalized','Position',[0.05 0.05 0.9 0.35]);
for plot_idx = 1:3
    subplot(1,3,plot_idx);
    N_current = Ns(plot_idx);
    
    if plot_idx > length(results_metrics) || isempty(results_metrics{plot_idx})
        fprintf('WARNING: No metrics available for N=%d, skipping capacity plot\n', N_current);
        continue;
    end
    
    metrics = results_metrics{plot_idx};
    
    plot(1:T, metrics.capacity_available, 'b-', 'LineWidth', 2.5); hold on;
    plot(1:T, metrics.capacity_allocated, 'r--', 'LineWidth', 2.5);
    
    % Calculate and show utilization efficiency
    total_available = sum(metrics.capacity_available);
    total_allocated = sum(metrics.capacity_allocated);
    utilization_pct = (total_allocated / total_available) * 100;
    
    grid on;
    xlabel('Time Period (hour)','FontSize',11);
    ylabel('Energy (kWh)','FontSize',11);
    title(sprintf('Capacity Dynamics (N=%d, Util: %.1f%%)', N_current, utilization_pct),'FontSize',12,'FontWeight','bold');
    legend({'Available', 'Allocated'}, 'Location', 'northeast','FontSize',10);
    xlim([1 T]);
end
sgtitle('Dynamic Game: Capacity Utilization Across Different Market Sizes', 'FontSize', 14, 'FontWeight', 'bold');

% Figure 4: Strategic Behavior Evolution - All N values
figure('Color','w','Units','normalized','Position',[0.05 0.05 0.9 0.35]);
for plot_idx = 1:3
    subplot(1,3,plot_idx);
    N_current = Ns(plot_idx);
    
    if plot_idx > length(results_metrics) || isempty(results_metrics{plot_idx})
        fprintf('WARNING: No metrics available for N=%d, skipping behavior plot\n', N_current);
        continue;
    end
    
    metrics = results_metrics{plot_idx};
    
    yyaxis left
    plot(1:T, metrics.avg_bid_intensity, 'LineWidth', 2.5, 'Color', [0.2 0.6 0.8]);
    ylabel('Avg Bid Intensity ($/kWh)','FontSize',11);
    ylim([0 max(metrics.avg_bid_intensity)*1.2]);
    
    yyaxis right
    plot(1:T, metrics.competition_index, 'LineWidth', 2.5, 'Color', [0.8 0.4 0.2]);
    ylabel('Competition Index','FontSize',11);
    ylim([0 max(max(metrics.competition_index)*1.2, 2)]);
    
    xlabel('Time Period (hour)','FontSize',11);
    title(sprintf('Strategic Behavior (N=%d)', N_current),'FontSize',12,'FontWeight','bold');
    grid on;
    xlim([1 T]);
    
    % Add legend
    if plot_idx == 3
        legend({'Bid Intensity', 'Competition'}, 'Location', 'northwest','FontSize',9);
    end
end
sgtitle('Dynamic Game: Strategic Behavior Evolution Across Different Market Sizes', 'FontSize', 14, 'FontWeight', 'bold');

% Remaining figures (5-7) for detailed analysis...
% [Code continues with comprehensive analysis plots]

%% LOCAL FUNCTIONS - BID GENERATORS

function combBids = generate_combinatorial_bids(N, load_data)
    combBids = cell(N,1);
    for hh = 1:N
        avg_load = load_data(hh, 2);
        max_load = load_data(hh, 3);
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

%% DYNAMIC GAME AUCTION MECHANISM - ENHANCED GAME THEORY

function [q_alloc, payments, seller_surplus, battery_cycle, metrics] = run_dynamic_game_auction(N, T, combBids, P_dc_max, SOC0, SOC_min, seller_reserve, p_max, a, b)
    % Initialize state variables
    q_alloc = zeros(N,1);
    payments = zeros(N,1);
    seller_surplus = 0;
    battery_cycle = 0;
    SOC = SOC0;
    
    % Extract total energy needs per household from bundles
    total_desired = zeros(N,1);
    for i = 1:N
        bundles = combBids{i}.bundles;
        for bb = 1:length(bundles)
            total_desired(i) = total_desired(i) + bundles{bb}.energy_required;
        end
    end
    
    % DYNAMIC GAME STATE TRACKING
    % Each player maintains:
    % 1. Belief about other players' remaining demand
    % 2. Expected future capacity availability
    % 3. Strategic type (patient vs urgent)
    % 4. Learning about market dynamics
    
    remaining_demand = total_desired;
    
    % Player-specific strategy parameters
    player_types = rand(N,1); % 0=patient, 1=urgent
    patience_factor = 0.3 + 0.7 * player_types; % How willing to wait
    
    % Belief states about competitors
    player_beliefs = struct();
    player_beliefs.competitor_demand = repmat(mean(total_desired), N, 1); % Initial belief
    player_beliefs.competitor_aggression = ones(N,1) * 0.5; % Belief about how aggressive others are
    player_beliefs.price_expectations = ones(N,T) * seller_reserve * 2; % Expected prices over time
    
    % Historical observations for learning
    history = struct();
    history.observed_prices = zeros(N,T);
    history.observed_allocations = zeros(N,T);
    history.observed_competition = zeros(N,T);
    history.win_rate = zeros(N,1);
    history.attempts = zeros(N,1);
    
    % Tracking metrics
    price_history = zeros(T,1);
    capacity_available = zeros(T,1);
    capacity_allocated = zeros(T,1);
    avg_bid_intensity = zeros(T,1);
    competition_index = zeros(T,1);
    
    % DYNAMIC GAME LOOP
    for t = 1:T
        % Calculate available capacity this period
        capacity = min(P_dc_max, max(0, SOC - SOC_min));
        capacity_available(t) = capacity;
        
        if capacity <= 1e-6 || sum(remaining_demand) <= 1e-6
            price_history(t) = seller_reserve;
            continue;
        end
        
        % STAGE 1: INFORMATION UPDATE & BELIEF REVISION
        % Players observe previous period outcomes and update beliefs
        if t > 1
            for i = 1:N
                % Update belief about total competition based on observed clearing
                observed_total_demand = capacity_allocated(t-1) / capacity_available(t-1);
                player_beliefs.competitor_demand(i) = 0.7 * player_beliefs.competitor_demand(i) + ...
                                                      0.3 * observed_total_demand * capacity_available(t-1) * N;
                
                % Update price expectations using exponential smoothing
                if t < T
                    player_beliefs.price_expectations(i,t+1:end) = ...
                        0.6 * player_beliefs.price_expectations(i,t+1:end) + ...
                        0.4 * price_history(t-1);
                end
                
                % Learn about competition intensity
                if history.attempts(i) > 0
                    history.win_rate(i) = sum(history.observed_allocations(i,1:t-1) > 0) / history.attempts(i);
                    
                    % Adjust aggression belief based on win rate
                    if history.win_rate(i) < 0.3
                        player_beliefs.competitor_aggression(i) = min(1, player_beliefs.competitor_aggression(i) + 0.1);
                    elseif history.win_rate(i) > 0.7
                        player_beliefs.competitor_aggression(i) = max(0, player_beliefs.competitor_aggression(i) - 0.05);
                    end
                end
            end
        end
        
        % STAGE 2: STRATEGIC BID FORMULATION
        % Each player solves a dynamic optimization problem
        bids_this_period = zeros(N,3); % [household_id, energy_requested, bid_price_per_unit]
        
        for i = 1:N
            if remaining_demand(i) <= 1e-6
                continue;
            end
            
            % TIME-DEPENDENT FACTORS
            time_remaining = T - t + 1;
            time_progress = t / T; % 0 to 1
            
            % Progressive urgency: starts moderate, accelerates dramatically at end
            if time_progress < 0.33 % Early game (periods 1-8)
                % Testing phase: moderate urgency
                time_urgency = 0.8 + 0.4 * time_progress;
            elseif time_progress < 0.67 % Mid game (periods 9-16)
                % Learning phase: rising urgency as scarcity becomes apparent
                time_urgency = 1.2 + 0.8 * (time_progress - 0.33) / 0.34;
            else % Late game (periods 17-24)
                % Panic phase: exponential urgency spike
                time_urgency = 2.0 + 3.0 * exp(5 * (time_progress - 0.67) / 0.33);
            end
            
            % CAPACITY SCARCITY ASSESSMENT
            total_remaining_demand = sum(remaining_demand);
            expected_future_capacity = capacity * time_remaining * 0.8; % Conservative estimate
            scarcity_ratio = total_remaining_demand / max(expected_future_capacity, 1);
            capacity_stress = min(2, scarcity_ratio); % How tight the market is
            
            % STRATEGIC QUANTITY DECISION
            % Players choose quantity based on:
            % - Their patience level
            % - Expected future competition
            % - Current capacity stress
            
            optimal_pace = remaining_demand(i) / time_remaining;
            
            if player_types(i) > 0.6 % Urgent player
                % Front-load demand, less patient
                quantity_multiplier = 1.5 + 0.5 * capacity_stress;
            else % Patient player
                % More strategic, wait if competition is high
                if capacity_stress > 1.5
                    quantity_multiplier = 0.5; % Wait for better opportunity
                else
                    quantity_multiplier = 1.0;
                end
            end
            
            bid_quantity = min(remaining_demand(i), ...
                              optimal_pace * quantity_multiplier * (1 + 0.3*rand()));
            
            % STRATEGIC PRICE DECISION
            % Players consider:
            % 1. Their marginal valuation (from utility function)
            % 2. Expected future prices
            % 3. Competition intensity
            % 4. Time urgency
            % 5. Past success rate
            
            % Base valuation (marginal utility)
            current_marginal_value = a(i) - 2 * b(i) * q_alloc(i);
            
            % Expected price trajectory
            expected_current_price = player_beliefs.price_expectations(i,t);
            expected_future_avg_price = mean(player_beliefs.price_expectations(i,t+1:end));
            
            % STRATEGIC PRICE DECISION
            % Players consider:
            % 1. Their marginal valuation (from utility function)
            % 2. Expected future prices
            % 3. Competition intensity
            % 4. Time urgency (with distinct phases)
            % 5. Past success rate
            
            % Base valuation (marginal utility)
            current_marginal_value = a(i) - 2 * b(i) * q_alloc(i);
            
            % Expected price trajectory
            expected_current_price = player_beliefs.price_expectations(i,t);
            expected_future_avg_price = mean(player_beliefs.price_expectations(i,t+1:end));
            
            % Price premium decision based on game phase
            if time_progress < 0.33 % EARLY GAME: Cautious, testing market
                % Players bid conservatively, learning market dynamics
                base_premium = 0.9 + 0.3 * rand();
                urgency_multiplier = 1.0 + 0.2 * capacity_stress;
                
            elseif time_progress < 0.67 % MID GAME: Rising awareness
                % Players recognize scarcity, start bidding more aggressively
                base_premium = 1.1 + 0.4 * capacity_stress;
                urgency_multiplier = 1.2 + 0.5 * (time_progress - 0.33) / 0.34;
                
                % Learning adjustment: successful players stay moderate, losers escalate
                if history.win_rate(i) < 0.3 && history.attempts(i) > 5
                    urgency_multiplier = urgency_multiplier * 1.3;
                end
                
            else % LATE GAME: Panic and dramatic spikes
                % Desperation kicks in, players willing to pay much more
                time_desperation = exp(3 * (time_progress - 0.67) / 0.33);
                base_premium = 1.5 + 0.8 * capacity_stress;
                urgency_multiplier = 1.5 + time_desperation;
                
                % Players with unfulfilled demand panic
                fulfillment_ratio = q_alloc(i) / max(total_desired(i), 1e-6);
                if fulfillment_ratio < 0.5
                    urgency_multiplier = urgency_multiplier * (2 - fulfillment_ratio);
                end
            end
            
            price_premium = base_premium * urgency_multiplier;
            
            % BEST RESPONSE CALCULATION
            % Player's bid responds to beliefs about competitors
            if history.win_rate(i) < 0.3 && history.attempts(i) > 3
                % Losing too often: increase bid aggressiveness
                competitive_adjustment = 1.3;
            elseif history.win_rate(i) > 0.8 && history.attempts(i) > 3
                % Winning too easily: can afford to bid lower
                competitive_adjustment = 0.9;
            else
                competitive_adjustment = 1.0;
            end
            
            % Option value of waiting (only relevant in early/mid game)
            if time_progress < 0.67 && time_remaining > 1
                wait_option_value = max(0, expected_future_avg_price - expected_current_price);
                if wait_option_value > 0.05 && player_types(i) < 0.4 % Patient players consider waiting
                    price_premium = price_premium * 0.85; % Bid less aggressively to preserve option
                end
            end
            
            % Final strategic price
            strategic_price = current_marginal_value * price_premium * competitive_adjustment;
            
            % Bounds and rationality constraints
            strategic_price = min(strategic_price, p_max);
            strategic_price = max(strategic_price, seller_reserve);
            
            % Don't bid above valuation (rational) - but allow slight overbidding in panic
            if time_progress > 0.8 % Late panic allows some irrationality
                strategic_price = min(strategic_price, current_marginal_value * 1.1);
            else
                strategic_price = min(strategic_price, current_marginal_value);
            end
            
            bids_this_period(i,:) = [i, bid_quantity, strategic_price];
            history.attempts(i) = history.attempts(i) + 1;
        end
        
        % Remove zero bids
        active_bids = bids_this_period(bids_this_period(:,2) > 1e-6, :);
        
        if isempty(active_bids)
            price_history(t) = seller_reserve;
            continue;
        end
        
        % STAGE 3: MARKET CLEARING (UNIFORM PRICE AUCTION)
        [sorted_prices, idx] = sort(active_bids(:,3), 'descend');
        sorted_bids = active_bids(idx, :);
        
        allocated_this_period = 0;
        winning_bids = [];
        marginal_bid_price = seller_reserve;
        
        for k = 1:size(sorted_bids,1)
            i = sorted_bids(k,1);
            requested = sorted_bids(k,2);
            bid_price = sorted_bids(k,3);
            
            if bid_price < seller_reserve
                break;
            end
            
            allocate = min(requested, capacity - allocated_this_period);
            
            if allocate > 1e-6
                winning_bids = [winning_bids; i, allocate, bid_price]; %#ok<AGROW>
                allocated_this_period = allocated_this_period + allocate;
                marginal_bid_price = bid_price; % Track marginal price
            end
            
            if allocated_this_period >= capacity - 1e-6
                break;
            end
        end
        
        % Determine clearing price (uniform price auction)
        if size(sorted_bids,1) > size(winning_bids,1)
            % Marginal price = highest rejected bid
            clearing_price = max(seller_reserve, sorted_bids(size(winning_bids,1)+1, 3));
        else
            % All bids accepted: use lowest winning bid
            clearing_price = max(seller_reserve, marginal_bid_price);
        end
        
        price_history(t) = clearing_price;
        capacity_allocated(t) = allocated_this_period;
        
        % Calculate competition index (demand-to-supply ratio at clearing price)
        total_bid_quantity = sum(sorted_bids(sorted_bids(:,3) >= clearing_price, 2));
        competition_index(t) = total_bid_quantity / max(capacity, 1e-6);
        
        % STAGE 4: ALLOCATION, PAYMENT & LEARNING
        for k = 1:size(winning_bids,1)
            i = winning_bids(k,1);
            allocated = winning_bids(k,2);
            bid_price = winning_bids(k,3);
            
            % Allocate energy
            q_alloc(i) = q_alloc(i) + allocated;
            remaining_demand(i) = remaining_demand(i) - allocated;
            
            % Payment at uniform clearing price
            payment = clearing_price * allocated;
            payments(i) = payments(i) + payment;
            
            % Seller surplus
            seller_surplus = seller_surplus + (clearing_price - seller_reserve) * allocated;
            battery_cycle = battery_cycle + allocated;
            
            % Record observations for learning
            history.observed_prices(i,t) = clearing_price;
            history.observed_allocations(i,t) = allocated;
            history.observed_competition(i,t) = competition_index(t);
            
            % BAYESIAN LEARNING: Update beliefs based on outcome
            % If player overbid significantly, reduce future aggression
            overbid_amount = bid_price - clearing_price;
            if overbid_amount > 0.1
                player_beliefs.competitor_aggression(i) = player_beliefs.competitor_aggression(i) * 0.95;
            end
        end
        
        % Losers also learn from market outcomes
        losers = setdiff(1:N, winning_bids(:,1)');
        for i = losers
            if remaining_demand(i) > 1e-6 && bids_this_period(i,2) > 0
                % Record that they lost
                history.observed_prices(i,t) = clearing_price;
                history.observed_allocations(i,t) = 0;
                history.observed_competition(i,t) = competition_index(t);
                
                % Learn: Market was more competitive than expected
                player_beliefs.competitor_aggression(i) = min(1, player_beliefs.competitor_aggression(i) * 1.1);
                
                % If consistently losing, become more urgent
                if history.win_rate(i) < 0.2 && history.attempts(i) > 5
                    player_types(i) = min(1, player_types(i) + 0.1); % Become more urgent
                end
            end
        end
        
        % Calculate average bid intensity
        if ~isempty(active_bids)
            avg_bid_intensity(t) = mean(active_bids(:,3));
        end
        
        % Update battery state
        SOC = SOC - allocated_this_period;
    end
    
    % Package metrics for visualization
    metrics = struct();
    metrics.price_history = price_history;
    metrics.capacity_available = capacity_available;
    metrics.capacity_allocated = capacity_allocated;
    metrics.avg_bid_intensity = avg_bid_intensity;
    metrics.competition_index = competition_index;
    metrics.player_types = player_types;
    metrics.final_beliefs = player_beliefs;
    metrics.learning_history = history;
end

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