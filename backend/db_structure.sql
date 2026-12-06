CREATE DATABASE IF NOT EXISTS suroom_db;

USE suroom_db;

CREATE TABLE IF NOT EXISTS `room` (
	`building` VARCHAR(255) NOT NULL,
	`code` VARCHAR(255) NOT NULL,
	`description` TEXT(65535),
	`category` TEXT(65535),
	`efficiency` FLOAT,
	`capacity` INTEGER,
	`attributes` TEXT(65535),
	`location` JSON,
	`aliases` TEXT(65535),
	`tourURL` VARCHAR(255),
	PRIMARY KEY(`building`, `code`)
);


CREATE TABLE IF NOT EXISTS `building` (
	`id` VARCHAR(255) NOT NULL,
	`name` TEXT(65535),
	`location` JSON,
	PRIMARY KEY(`id`)
);


CREATE TABLE IF NOT EXISTS `event` (
	`id` VARCHAR(255) NOT NULL,
	`building` VARCHAR(255) NOT NULL,
	`roomcode` VARCHAR(255) NOT NULL,
	`isCourse` BOOLEAN NOT NULL DEFAULT FALSE,
	`isRepeat` BOOLEAN NOT NULL DEFAULT FALSE,
	`startRepeat` DATE,
	`endRepeat` DATE,
	`startTime` TIME NOT NULL,
	`endTime` TIME NOT NULL,
	`courseInfo` JSON,
	`eventName` TEXT(65535) NOT NULL,
	`occupier` TEXT(65535) NOT NULL,
	`additionalInfo` JSON,
	`clubCode` VARCHAR(255),
	`clubEstimated` BOOLEAN
);


CREATE TABLE IF NOT EXISTS `claim` (
	`user` VARCHAR(255) NOT NULL,
	`building` VARCHAR(255) NOT NULL,
	`room` VARCHAR(255) NOT NULL,
	`until` TIMESTAMP NOT NULL,
	`reason` TEXT(65535),
	`start` TIMESTAMP,
	`lastConfirmed` TIMESTAMP,
	PRIMARY KEY(`user`)
);


CREATE TABLE IF NOT EXISTS `clubs` (
	`code` VARCHAR(255) NOT NULL,
	`name` VARCHAR(255) NOT NULL,
	`logoURL` VARCHAR(255),
	`hideCode` BOOLEAN NOT NULL DEFAULT FALSE,
	PRIMARY KEY(`code`)
);


CREATE TABLE IF NOT EXISTS `user` (
	`email` VARCHAR(255) NOT NULL,
	`name` VARCHAR(255) NOT NULL,
	`preferredClub` VARCHAR(255),
	`settings` JSON,
	PRIMARY KEY(`email`)
);


CREATE TABLE IF NOT EXISTS `club_memberships` (
	`club` VARCHAR(255) NOT NULL,
	`email` VARCHAR(255) NOT NULL,
	`isHardcoded` BOOLEAN,
	PRIMARY KEY(`club`, `email`)
);


CREATE TABLE IF NOT EXISTS `hardcodedBuilding` (
	`id` VARCHAR(255) NOT NULL,
	`name` VARCHAR(255) NOT NULL,
	PRIMARY KEY(`id`)
);


CREATE TABLE IF NOT EXISTS `hardcodedRoom` (
	`building` VARCHAR(255) NOT NULL,
	`code` VARCHAR(255) NOT NULL,
	`description` VARCHAR(255),
	`attributes` TEXT(65535),
	`aliases` TEXT(65535),
	PRIMARY KEY(`building`, `code`)
);


CREATE TABLE IF NOT EXISTS `hardcodedClub` (
	`code` VARCHAR(255) NOT NULL,
	`name` VARCHAR(255),
	`logoURL` JSON,
	`hideCode` BOOLEAN NOT NULL DEFAULT FALSE,
	PRIMARY KEY(`code`)
);


CREATE TABLE IF NOT EXISTS `session` (
	`token` VARCHAR(128) NOT NULL,
	`user` VARCHAR(255) NOT NULL,
	`lastContact` TIMESTAMP NOT NULL,
	PRIMARY KEY(`token`)
);


ALTER TABLE `building`
ADD FOREIGN KEY(`id`) REFERENCES `room`(`building`)
ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE `event`
ADD FOREIGN KEY(`building`) REFERENCES `room`(`building`)
ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE `event`
ADD FOREIGN KEY(`roomcode`) REFERENCES `room`(`code`)
ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE `claim`
ADD FOREIGN KEY(`building`) REFERENCES `room`(`building`)
ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE `claim`
ADD FOREIGN KEY(`room`) REFERENCES `room`(`code`)
ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE `event`
ADD FOREIGN KEY(`clubCode`) REFERENCES `clubs`(`code`)
ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE `club_memberships`
ADD FOREIGN KEY(`club`) REFERENCES `clubs`(`code`)
ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE `club_memberships`
ADD FOREIGN KEY(`email`) REFERENCES `user`(`email`)
ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE `user`
ADD FOREIGN KEY(`preferredClub`) REFERENCES `clubs`(`code`)
ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE `hardcodedBuilding`
ADD FOREIGN KEY(`id`) REFERENCES `building`(`id`)
ON UPDATE CASCADE ON DELETE NO ACTION;
ALTER TABLE `hardcodedRoom`
ADD FOREIGN KEY(`building`) REFERENCES `room`(`building`)
ON UPDATE CASCADE ON DELETE NO ACTION;
ALTER TABLE `hardcodedRoom`
ADD FOREIGN KEY(`code`) REFERENCES `room`(`code`)
ON UPDATE CASCADE ON DELETE NO ACTION;
ALTER TABLE `hardcodedClub`
ADD FOREIGN KEY(`code`) REFERENCES `clubs`(`code`)
ON UPDATE CASCADE ON DELETE NO ACTION;
ALTER TABLE `session`
ADD FOREIGN KEY(`user`) REFERENCES `user`(`email`)
ON UPDATE CASCADE ON DELETE CASCADE;